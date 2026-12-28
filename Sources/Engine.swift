import AppKit
import Darwin

/// Resolve links simbólicos e normaliza o caminho de forma consistente (inclusive /tmp → /private/tmp).
func caminhoCanonico(_ caminho: String) -> String {
    if let r = realpath(caminho, nil) {
        defer { free(r) }
        return String(cString: r)
    }
    return URL(fileURLWithPath: caminho).standardized.path
}

/// HOME vem do ambiente para permitir testar com uma pasta falsa.
let home = caminhoCanonico(ProcessInfo.processInfo.environment["HOME"] ?? NSHomeDirectory())

struct Falha: LocalizedError {
    let errorDescription: String?
    init(_ texto: String) { errorDescription = texto }
}

struct OperacaoCancelada: Error {}

/// Sinal de cancelamento seguro para ler de threads em segundo plano.
final class Cancelamento: @unchecked Sendable {
    private let trava = NSLock()
    private var canceladoFlag = false

    func cancelar() {
        trava.lock()
        canceladoFlag = true
        trava.unlock()
    }

    var cancelado: Bool {
        trava.lock()
        defer { trava.unlock() }
        return canceladoFlag
    }
}

struct ResultadoShell {
    let status: Int32
    let out: String
    let err: String
    let tempoEsgotado: Bool
    let cancelado: Bool
}

enum Shell {
    static let path: String = {
        let nvm = home + "/.nvm/versions/node"
        let versoes = (try? FileManager.default.contentsOfDirectory(atPath: nvm)) ?? []
        let node = versoes.max { $0.compare($1, options: .numeric) == .orderedAscending }
        return (node.map { ["\(nvm)/\($0)/bin"] } ?? [])
            .appending([
                home + "/.local/bin",
                home + "/.bun/bin",
                home + "/.local/share/pnpm",
                home + "/.cargo/bin",
                "/opt/homebrew/bin",
                "/opt/homebrew/sbin",
                "/usr/local/bin",
                "/usr/local/share/dotnet",
                "/usr/bin",
                "/bin",
            ])
            .joined(separator: ":")
    }()

    static func run(_ args: [String], timeout: TimeInterval = 30,
                    cancelamento: Cancelamento? = nil) -> ResultadoShell {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        p.arguments = args
        var env = ProcessInfo.processInfo.environment
        env["PATH"] = path
        env["LC_ALL"] = "C"
        env["LANG"] = "C"
        p.environment = env
        p.currentDirectoryURL = URL(fileURLWithPath: home)
        let out = Pipe(), err = Pipe()
        p.standardOutput = out
        p.standardError = err
        p.standardInput = FileHandle.nullDevice

        let terminou = DispatchSemaphore(value: 0)
        p.terminationHandler = { _ in terminou.signal() }
        do { try p.run() } catch {
            return ResultadoShell(status: -1, out: "", err: error.localizedDescription,
                                  tempoEsgotado: false, cancelado: false)
        }

        let caixa = CaixaDados()
        let leitores = DispatchGroup()
        leitores.enter()
        DispatchQueue.global(qos: .utility).async {
            let dados = out.fileHandleForReading.readDataToEndOfFile()
            caixa.guardarSaida(dados)
            leitores.leave()
        }
        leitores.enter()
        DispatchQueue.global(qos: .utility).async {
            let dados = err.fileHandleForReading.readDataToEndOfFile()
            caixa.guardarErro(dados)
            leitores.leave()
        }

        let prazo = Date().addingTimeInterval(timeout)
        var tempoEsgotado = false
        var cancelado = false
        var saiu = false

        while true {
            if terminou.wait(timeout: .now() + 0.05) == .success {
                saiu = true
                break
            }
            if cancelamento?.cancelado == true {
                cancelado = true
                if p.isRunning { p.terminate() }
                break
            }
            if Date() >= prazo {
                tempoEsgotado = true
                if p.isRunning { p.terminate() }
                break
            }
        }

        if !saiu {
            if terminou.wait(timeout: .now() + 1) == .timedOut {
                if p.isRunning { kill(p.processIdentifier, SIGKILL) }
                _ = terminou.wait(timeout: .now() + 1)
            }
        }

        // Não bloqueia a UI caso um processo filho herde os pipes e demore a fechar.
        _ = leitores.wait(timeout: .now() + 2)
        let dados = caixa.ler()
        let status: Int32 = p.isRunning ? -2 : p.terminationStatus
        return ResultadoShell(
            status: status,
            out: String(decoding: dados.saida, as: UTF8.self),
            err: String(decoding: dados.erro, as: UTF8.self),
            tempoEsgotado: tempoEsgotado,
            cancelado: cancelado
        )
    }

    static func check(_ args: [String], timeout: TimeInterval = 600,
                      cancelamento: Cancelamento? = nil) throws {
        let r = run(args, timeout: timeout, cancelamento: cancelamento)
        if r.cancelado { throw OperacaoCancelada() }
        if r.tempoEsgotado {
            throw Falha("\(args.first ?? "comando") excedeu o tempo limite")
        }
        if r.status != 0 {
            let linha = r.err.split(separator: "\n").last.map(String.init)
            throw Falha(linha ?? "\(args.first ?? "comando") terminou com código \(r.status)")
        }
    }
}

private final class CaixaDados: @unchecked Sendable {
    private let trava = NSLock()
    private var saida = Data()
    private var erro = Data()

    func guardarSaida(_ dados: Data) {
        trava.lock()
        saida = dados
        trava.unlock()
    }

    func guardarErro(_ dados: Data) {
        trava.lock()
        erro = dados
        trava.unlock()
    }

    func ler() -> (saida: Data, erro: Data) {
        trava.lock()
        defer { trava.unlock() }
        return (saida, erro)
    }
}

extension Array {
    func appending(_ outros: [Element]) -> [Element] { self + outros }
}

func exibirCaminho(_ caminho: String) -> String {
    if caminho == home { return "~" }
    if caminho.hasPrefix(home + "/") { return "~" + String(caminho.dropFirst(home.count)) }
    return caminho
}

/// Bytes ocupados pelos caminhos. nil quando existe algo que não pode ser lido.
func tamanho(_ caminhos: [String], timeout: TimeInterval = 120) -> Int64? {
    let existentes = caminhos.filter { FileManager.default.fileExists(atPath: $0) }
    if existentes.isEmpty { return 0 }
    let r = Shell.run(["du", "-skx"] + existentes, timeout: timeout)
    if r.status != 0 || r.tempoEsgotado { return nil }
    let linhas = r.out.split(separator: "\n")
    if linhas.isEmpty { return nil }
    var total: Int64 = 0
    for linha in linhas {
        guard let kb = linha.split(separator: "\t", maxSplits: 1).first.flatMap({ Int64($0) }) else {
            return nil
        }
        total += kb * 1024
    }
    return total
}

/// Recusa caminhos fora da raiz autorizada (por padrão, a home) ou que passem por link simbólico.
func validar(_ caminho: String, raiz: String = home) throws {
    let base = caminhoCanonico(raiz)
    let real = caminhoCanonico(caminho)
    guard caminho.hasPrefix(base + "/"), real.hasPrefix(base + "/"), real == caminho else {
        throw Falha("Caminho recusado (link simbólico ou fora da pasta autorizada): \(caminho)")
    }
}

func apagar(_ caminhos: [String], aPropriaPasta: Bool,
            cancelamento: Cancelamento? = nil, raiz: String = home) throws {
    let fm = FileManager.default
    var erros: [String] = []
    for caminho in caminhos where fm.fileExists(atPath: caminho) {
        if cancelamento?.cancelado == true { throw OperacaoCancelada() }
        try validar(caminho, raiz: raiz)
        let alvos = aPropriaPasta ? [caminho] : try fm.contentsOfDirectory(atPath: caminho).map { caminho + "/" + $0 }
        for alvo in alvos {
            if cancelamento?.cancelado == true { throw OperacaoCancelada() }
            // removeItem num link simbólico apaga só o link, nunca o destino
            do { try fm.removeItem(atPath: alvo) } catch { erros.append(error.localizedDescription) }
        }
    }
    if let primeiro = erros.first { throw Falha("\(erros.count) item(ns) não apagado(s): \(primeiro)") }
}

func appsAbertos(_ nomes: [String]) -> [String] {
    let abertos = NSWorkspace.shared.runningApplications.compactMap {
        $0.bundleURL?.deletingPathExtension().lastPathComponent
    }
    return nomes.filter { abertos.contains($0) }
}
