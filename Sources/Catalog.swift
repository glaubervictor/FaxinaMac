import Foundation

struct Item: Identifiable {
    let id: String
    let grupo: String
    let nome: String
    var detalhe = ""
    var icone = ""                // vazio = ícone da categoria
    var apps: [String] = []       // precisam estar fechados
    var irreversivel = false      // dados que não voltam
    var parcial = false           // o comando libera só parte: "até X"
    var bytes: Int64? = nil       // nil = sem permissão para medir
    var caminhos: [String] = []
    var revisar = false           // só mostrar/revelar, nunca apagar pelo app
    var limpar: (Cancelamento?) throws -> Void
}

/// Pode ser marcado individualmente na lista (não é revisão manual, tem tamanho medido
/// e nenhum app relacionado está aberto). Itens irreversíveis continuam selecionáveis,
/// com o aviso e a confirmação extra na hora de apagar.
func selecionavel(_ item: Item) -> Bool {
    !item.revisar && item.bytes != nil && appsAbertos(item.apps).isEmpty
}

struct Categoria {
    let nome: String
    let icone: String
    let cor: UInt32
}

let categorias = [
    Categoria(nome: "Navegadores", icone: "globe", cor: 0x4C8DFF),
    Categoria(nome: "Apps", icone: "square.grid.2x2.fill", cor: 0xA678F0),
    Categoria(nome: "Desenvolvimento", icone: "hammer.fill", cor: 0xF29B38),
    Categoria(nome: "Caches diversos", icone: "archivebox.fill", cor: 0x35B8A6),
    Categoria(nome: "Sistema", icone: "gearshape.fill", cor: 0x8A94A6),
    Categoria(nome: "Docker", icone: "shippingbox.fill", cor: 0x2F6BFF),
    Categoria(nome: "Versões do Rider", icone: "clock.arrow.circlepath", cor: 0xE766C0),
    Categoria(nome: "Revisar manualmente", icone: "eye.fill", cor: 0xE07A5F),
]

private let fm = FileManager.default

private func subpastas(_ caminho: String) -> [String] {
    ((try? fm.contentsOfDirectory(atPath: caminho)) ?? []).sorted().filter {
        let atributos = try? fm.attributesOfItem(atPath: caminho + "/" + $0)
        return atributos?[.type] as? FileAttributeType == .typeDirectory
    }
}

private func pastas(_ id: String, _ grupo: String, _ nome: String, _ relativos: [String],
                    detalhe: String = "", apps: [String] = [], aPropria: Bool = false,
                    irreversivel: Bool = false, icone: String = "") -> () -> Item? {
    return {
        let caminhos = relativos.map { home + "/" + $0 }
        let bytes = tamanho(caminhos)
        if bytes == 0 { return nil }
        return Item(id: id, grupo: grupo, nome: nome, detalhe: detalhe, icone: icone, apps: apps,
                    irreversivel: irreversivel, bytes: bytes, caminhos: caminhos,
                    limpar: { cancelamento in
                        try apagar(caminhos, aPropriaPasta: aPropria, cancelamento: cancelamento)
                    })
    }
}

private func ferramenta(_ id: String, _ nome: String, medir: [String], comando: [String],
                        detalhe: String, parcial: Bool = false) -> () -> Item? {
    return {
        let bytes = tamanho(medir)
        if bytes == 0 { return nil }
        return Item(id: id, grupo: "Desenvolvimento", nome: nome, detalhe: detalhe, parcial: parcial,
                    bytes: bytes, caminhos: medir,
                    limpar: { cancelamento in
                        try Shell.check(comando, cancelamento: cancelamento)
                    })
    }
}

private func revisao(_ id: String, _ nome: String, _ relativos: [String],
                     _ detalhe: String, icone: String = "") -> () -> Item? {
    return {
        let caminhos = relativos.map { home + "/" + $0 }
        guard caminhos.contains(where: { fm.fileExists(atPath: $0) }) else { return nil }
        let bytes = tamanho(caminhos, timeout: 180)
        if bytes == 0 { return nil }
        return Item(id: id, grupo: "Revisar manualmente", nome: nome, detalhe: detalhe, icone: icone,
                    bytes: bytes, caminhos: caminhos, revisar: true, limpar: { _ in })
    }
}

/// Cada entrada mede um item; são executadas em paralelo.
func medidores() -> [() -> Item?] {
    let c = "Library/Caches/"
    let cursor = "Library/Application Support/Cursor/"
    var lista: [() -> Item?] = [
        pastas("dia", "Navegadores", "Dia", [c + "Dia"], detalhe: "Cache do navegador Dia", apps: ["Dia"]),
        pastas("chrome", "Navegadores", "Google Chrome", [c + "Google"], detalhe: "Cache do Google Chrome", apps: ["Google Chrome"]),
        pastas("jetbrains", "Desenvolvimento", "JetBrains (índices)", [c + "JetBrains"],
               detalhe: "O Rider reindexa ao abrir", apps: ["Rider"]),
        pastas("spotify", "Apps", "Spotify", [c + "com.spotify.client"],
               detalhe: "Cache local do Spotify", apps: ["Spotify"], icone: "music.note"),
        pastas("shipit", "Apps", "Atualizações baixadas (ShipIt)", [c + "com.anysphere.sand.ShipIt"],
               detalhe: "Atualizações baixadas pelo ShipIt", icone: "arrow.down.circle.fill"),
        pastas("dotslash", "Desenvolvimento", "dotslash", [c + "dotslash"],
               detalhe: "Cache de ferramentas do dotslash"),
        pastas("cursor", "Apps", "Cursor", ["CachedData", "Cache", "GPUCache", "logs"].map { cursor + $0 },
               detalhe: "Caches e logs do Cursor", apps: ["Cursor"], icone: "cursorarrow"),
        pastas("logs", "Sistema", "Logs", ["Library/Logs"],
               detalhe: "Logs de aplicativos e do sistema", icone: "doc.text.fill"),
        pastas("lixeira", "Sistema", "Lixeira", [".Trash"],
               detalhe: "Apaga de vez o que está na Lixeira", irreversivel: true, icone: "trash.fill"),

        pastas("xcode-derived", "Desenvolvimento", "Xcode DerivedData",
               ["Library/Developer/Xcode/DerivedData"],
               detalhe: "Cache de build do Xcode; será regenerado", apps: ["Xcode"]),
        pastas("xcode-archives", "Desenvolvimento", "Xcode Archives",
               ["Library/Developer/Xcode/Archives"],
               detalhe: "Arquivos .xcarchive; não volta", apps: ["Xcode"], irreversivel: true),
        pastas("xcode-device-support", "Desenvolvimento", "Xcode DeviceSupport",
               ["Library/Developer/Xcode/iOS DeviceSupport",
                "Library/Developer/Xcode/watchOS DeviceSupport",
                "Library/Developer/Xcode/tvOS DeviceSupport"],
               detalhe: "Símbolos de depuração; baixados de novo ao conectar", apps: ["Xcode"]),
        pastas("xcode-sim-cache", "Desenvolvimento", "Simuladores (caches)",
               ["Library/Developer/CoreSimulator/Caches"],
               detalhe: "Caches de simuladores; regenerados", apps: ["Simulator", "Xcode"]),
        pastas("xcode-sim-devices", "Desenvolvimento", "Simuladores (dados e apps)",
               ["Library/Developer/CoreSimulator/Devices"],
               detalhe: "Apaga todos os simuladores e seus dados; não volta",
               apps: ["Simulator", "Xcode"], aPropria: true, irreversivel: true),

        pastas("gradle", "Desenvolvimento", "Gradle caches", [".gradle/caches"],
               detalhe: "Dependências baixadas; o Gradle baixa de novo",
               apps: ["Rider", "Android Studio", "IntelliJ IDEA", "PyCharm", "WebStorm", "PhpStorm", "CLion", "GoLand"]),
        pastas("maven", "Desenvolvimento", "Maven repositório local", [".m2/repository"],
               detalhe: "Dependências baixadas; o Maven baixa de novo",
               apps: ["Rider", "IntelliJ IDEA"]),

        pastas("uv", "Desenvolvimento", "uv (cache de pacotes)", ["Library/Caches/uv", ".cache/uv"],
               detalhe: "Cache do uv; pacotes são baixados de novo"),
        pastas("pip", "Desenvolvimento", "pip (cache de pacotes)", ["Library/Caches/pip", ".cache/pip"],
               detalhe: "Cache do pip; pacotes são baixados de novo"),
        pastas("go-build", "Desenvolvimento", "Go (cache de build)", ["Library/Caches/go-build", ".cache/go-build"],
               detalhe: "Cache de compilação do Go; regenerado"),
        pastas("go-mod", "Desenvolvimento", "Go (módulos baixados)", ["go/pkg/mod"],
               detalhe: "Módulos baixados; go mod download baixa de novo"),
        pastas("cargo", "Desenvolvimento", "Cargo (registry e checkouts)",
               [".cargo/registry", ".cargo/git/checkouts"],
               detalhe: "Pacotes e fontes do Cargo; baixados de novo no build"),
        pastas("bun", "Desenvolvimento", "Bun (cache de pacotes)", [".bun/install/cache"],
               detalhe: "Cache de pacotes do Bun"),
        pastas("android-avd", "Desenvolvimento", "Android (emuladores e dados)", [".android/avd"],
               detalhe: "Apaga todos os emuladores Android e dados; não volta",
               apps: ["Android Studio", "Emulator"], aPropria: true, irreversivel: true),

        revisao("revisar-ios-backup", "Backups do iPhone/iPad",
                ["Library/Application Support/MobileSync/Backup"],
                "Revise manualmente; backups podem ser restaurados no Finder"),
        revisao("revisar-mail", "Mail (mensagens e anexos)",
                ["Library/Mail", "Library/Containers/com.apple.mail/Data/Library/Mail Downloads"],
                "Revise manualmente; evite perder e-mails importantes"),
        revisao("revisar-fotos", "Biblioteca de Fotos",
                ["Pictures/Photos Library.photoslibrary"],
                "Revise manualmente; gerencie pelo app Fotos"),

        ferramenta("npm", "npm", medir: [home + "/.npm/_cacache"],
                   comando: ["npm", "cache", "clean", "--force"],
                   detalhe: "npm cache clean --force"),
        ferramenta("nuget", "NuGet", medir: [home + "/.nuget/packages", home + "/.local/share/NuGet"],
                   comando: ["dotnet", "nuget", "locals", "all", "--clear"],
                   detalhe: "O próximo restore baixa tudo de novo"),
        { let r = Shell.run(["pnpm", "store", "path"])
          return r.status != 0 ? nil : ferramenta("pnpm", "pnpm store", medir: [r.out.trimmingCharacters(in: .whitespacesAndNewlines)],
                    comando: ["pnpm", "store", "prune"], detalhe: "Remove só pacotes sem uso", parcial: true)() },
        { let r = Shell.run(["brew", "--cache"])
          return r.status != 0 ? nil : ferramenta("brew", "Homebrew", medir: [r.out.trimmingCharacters(in: .whitespacesAndNewlines)],
                    comando: ["brew", "cleanup", "--prune=all"], detalhe: "Downloads e versões antigas", parcial: true)() },
    ]

    // uv, pip e go-build já têm entradas específicas acima.
    let cachesComTratamento: Set<String> = ["uv", "pip", "go-build"]
    for nome in subpastas(home + "/.cache") where !cachesComTratamento.contains(nome) {
        lista.append(pastas("cache-" + nome, "Caches diversos", "~/.cache/" + nome, [".cache/" + nome],
                            detalhe: "Confira: pode ter modelos ou ferramentas baixadas"))
    }

    let suporte = "Library/Application Support/JetBrains"
    let versoes = subpastas(home + "/" + suporte).filter { $0.hasPrefix("Rider2") }
    let atual = versoes.max { $0.compare($1, options: .numeric) == .orderedAscending }
    for v in versoes {
        if v == atual {
            // Nunca apagar configurações/plugins da versão em uso; só o cache.
            lista.append(pastas("rider-" + v, "Versões do Rider", v + " (atual) — caches",
                                [c + "JetBrains/" + v],
                                detalhe: "Só caches; configurações e plugins preservados",
                                apps: ["Rider"]))
        } else {
            lista.append(pastas("rider-" + v, "Versões do Rider", v,
                                [suporte + "/" + v, c + "JetBrains/" + v],
                                detalhe: "Plugins, índices e histórico local desta versão",
                                apps: ["Rider"], aPropria: true, irreversivel: true))
        }
    }
    return lista
}

// MARK: - Docker

/// "1.5GB", "230.7kB (5%)" -> bytes (o Docker usa base 1000)
func bytesDocker(_ texto: String) -> Int64 {
    let primeiro = texto.trimmingCharacters(in: .whitespaces)
        .split(separator: " ").first.map(String.init) ?? ""
    let numeroTexto = primeiro.prefix { $0.isNumber || $0 == "." || $0 == "," }
    let numero = Double(String(numeroTexto).replacingOccurrences(of: ",", with: ".")) ?? 0
    let unidade = String(primeiro.drop { $0.isNumber || $0 == "." || $0 == "," })
    let fatores: [String: Double] = [
        "B": 1, "kB": 1e3, "KB": 1e3, "MB": 1e6, "GB": 1e9, "TB": 1e12, "PB": 1e15,
        "KiB": 1024, "MiB": 1_048_576, "GiB": 1_073_741_824, "TiB": 1_099_511_627_776,
    ]
    return Int64(numero * (fatores[unidade] ?? 0))
}

struct DockerDf: Decodable {
    struct Imagem: Decodable {
        let Repository: String
        let Tag: String
        let Containers: String
        let UniqueSize: String
    }
    struct Container: Decodable {
        let State: String?
        let Size: String?
        let Names: String?
    }
    struct Volume: Decodable {
        let Name: String
        let Links: String
        let Size: String
    }
    struct Cache: Decodable {
        let Size: String
        let InUse: String
    }
    let Images: [Imagem]?
    let Containers: [Container]?
    let Volumes: [Volume]?
    let BuildCache: [Cache]?
}

enum ResultadoDocker {
    case naoInstalado
    case parado(String)
    case erro(String)
    case ok([Item])
}

enum EstadoDocker {
    case naoInstalado
    case parado(String)
    case erro(String)
    case ok(Int)
}

private struct RedeDocker: Decodable {
    struct ValorQualquer: Decodable {
        init(from decoder: Decoder) throws {}
    }
    let Name: String
    let Containers: [String: ValorQualquer]?
}

private func redesNaoUsadas() -> Int? {
    let r = Shell.run(["docker", "network", "ls", "--filter", "type=custom", "--format", "{{.ID}}"], timeout: 15)
    guard r.status == 0, !r.tempoEsgotado else { return nil }
    let ids = r.out.split(whereSeparator: { $0.isWhitespace }).map(String.init)
    if ids.isEmpty { return 0 }
    let ins = Shell.run(["docker", "network", "inspect"] + ids, timeout: 15)
    guard ins.status == 0, !ins.tempoEsgotado, let dados = ins.out.data(using: .utf8),
          let redes = try? JSONDecoder().decode([RedeDocker].self, from: dados) else { return nil }
    return redes.filter { ($0.Containers ?? [:]).isEmpty }.count
}

func medirDocker() -> ResultadoDocker {
    let versao = Shell.run(["docker", "--version"], timeout: 5)
    if versao.tempoEsgotado {
        return .erro("Docker demorou para responder (tempo limite excedido).")
    }
    if versao.status != 0 { return .naoInstalado }

    let r = Shell.run(["docker", "system", "df", "-v", "--format", "{{json .}}"], timeout: 30)
    if r.tempoEsgotado { return .erro("Docker demorou para responder (tempo limite excedido).") }
    if r.status != 0 {
        let linha = r.err.split(separator: "\n").last
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) } ?? ""
        let baixo = linha.lowercased()
        let daemonParado = baixo.contains("cannot connect")
            || baixo.contains("is the docker daemon running")
            || baixo.contains("error during connect")
            || baixo.contains("connection refused")
            || (baixo.contains("daemon") && (baixo.contains("not running") || baixo.contains("stopped")))
        if daemonParado {
            return .parado("Docker não está rodando. Abra o Docker Desktop e atualize.")
        }
        return .erro(linha.isEmpty ? "Não foi possível consultar o Docker." : "Docker: \(linha)")
    }
    guard let dados = r.out.data(using: .utf8),
          let df = try? JSONDecoder().decode(DockerDf.self, from: dados) else {
        return .erro("Não foi possível ler a resposta do Docker. Atualize o Docker Desktop.")
    }

    var itens: [Item] = []
    func novo(_ id: String, _ nome: String, _ bytes: Int64, _ detalhe: String,
              irreversivel: Bool = false, parcial: Bool = false, _ comando: [String]) {
        itens.append(Item(id: id, grupo: "Docker", nome: nome, detalhe: detalhe,
                          irreversivel: irreversivel, parcial: parcial, bytes: bytes,
                          limpar: { cancelamento in
                              try Shell.check(["docker"] + comando, cancelamento: cancelamento)
                          }))
    }

    let cache = (df.BuildCache ?? []).filter { $0.InUse != "true" }.reduce(0) { $0 + bytesDocker($1.Size) }
    if cache > 0 {
        novo("docker-cache", "Build cache", cache, "docker builder prune -af",
             parcial: true, ["builder", "prune", "-af"])
    }

    let soltas = (df.Images ?? []).filter { $0.Repository == "<none>" && $0.Tag == "<none>" && $0.Containers == "0" }
    if !soltas.isEmpty {
        novo("docker-imagens", "Imagens sem tag (\(soltas.count))",
             soltas.reduce(0) { $0 + bytesDocker($1.UniqueSize) },
             "docker image prune -f", parcial: true, ["image", "prune", "-f"])
    }

    let parados = (df.Containers ?? []).filter {
        ["created", "exited", "dead"].contains(($0.State ?? "").lowercased())
    }
    if !parados.isEmpty {
        let bytes = parados.reduce(Int64(0)) { total, container in
            let tamanho = (container.Size ?? "0B").split(separator: " ").first.map(String.init) ?? "0B"
            return total + bytesDocker(tamanho)
        }
        novo("docker-containers", "Containers parados (\(parados.count))", bytes,
             "docker container prune -f", irreversivel: true, parcial: true,
             ["container", "prune", "-f"])
    }

    if let qtd = redesNaoUsadas(), qtd > 0 {
        novo("docker-redes", "Redes não usadas (\(qtd))", 0,
             "docker network prune -f", parcial: true, ["network", "prune", "-f"])
    }

    let livres = (df.Volumes ?? []).filter { $0.Links == "0" }
    let anonimos = livres.filter { $0.Name.count == 64 && $0.Name.allSatisfy(\.isHexDigit) }
    if !anonimos.isEmpty {
        novo("docker-anonimos", "Volumes anônimos sem container (\(anonimos.count))",
             anonimos.reduce(0) { $0 + bytesDocker($1.Size) }, "Podem ter dados de banco",
             irreversivel: true, ["volume", "rm"] + anonimos.map(\.Name))
    }
    let nomesAnonimos = Set(anonimos.map(\.Name))
    for v in livres.filter({ !nomesAnonimos.contains($0.Name) }).sorted(by: { $0.Name < $1.Name }) {
        novo("volume-" + v.Name, "Volume " + v.Name, bytesDocker(v.Size), "Dados de um projeto",
             irreversivel: true, ["volume", "rm", v.Name])
    }
    return .ok(itens)
}

func varrer(progresso: (([Item]) -> Void)? = nil) -> (itens: [Item], avisos: [String], estadoDocker: EstadoDocker) {
    let lista = medidores()
    var resultados = [Item?](repeating: nil, count: lista.count)
    var dockerItens: [Item] = []
    var avisoDocker: String? = nil
    var estadoDocker: EstadoDocker = .naoInstalado
    let trava = NSLock()

    func instantaneo() -> (itens: [Item], avisos: [String], estadoDocker: EstadoDocker) {
        trava.lock()
        defer { trava.unlock() }
        return (resultados.compactMap { $0 } + dockerItens, avisoDocker.map { [$0] } ?? [], estadoDocker)
    }

    DispatchQueue.concurrentPerform(iterations: lista.count + 1) { i in
        var mudou = false
        if i == lista.count {
            let resultado = medirDocker()
            trava.lock()
            switch resultado {
            case .naoInstalado:
                avisoDocker = nil
                estadoDocker = .naoInstalado
            case .parado(let mensagem):
                avisoDocker = mensagem
                estadoDocker = .parado(mensagem)
            case .erro(let mensagem):
                avisoDocker = mensagem
                estadoDocker = .erro(mensagem)
            case .ok(let itens):
                dockerItens = itens
                estadoDocker = .ok(itens.count)
            }
            trava.unlock()
            mudou = true
        } else {
            let item = lista[i]()
            trava.lock()
            resultados[i] = item
            trava.unlock()
            mudou = item != nil
        }
        if mudou, let progresso {
            progresso(instantaneo().itens)
        }
    }

    return instantaneo()
}

/// Confere de novo se o app está fechado na hora de apagar.
func executar(_ item: Item, cancelamento: Cancelamento? = nil) throws {
    if item.revisar { return }
    let abertos = appsAbertos(item.apps)
    if !abertos.isEmpty { throw Falha("Feche \(abertos.joined(separator: ", ")) antes") }
    try item.limpar(cancelamento)
}
