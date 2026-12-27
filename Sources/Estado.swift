import SwiftUI
import AppKit

func formatar(_ bytes: Int64) -> String {
    if bytes == 0 { return "0 B" }
    return ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
}

func abrirAjustesDisco() {
    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") {
        NSWorkspace.shared.open(url)
    }
}

func abrirDocker() {
    if FileManager.default.fileExists(atPath: "/Applications/Docker.app") {
        NSWorkspace.shared.open(URL(fileURLWithPath: "/Applications/Docker.app"))
    } else if let url = URL(string: "docker-desktop://") {
        NSWorkspace.shared.open(url)
    }
}

func revelarNoFinder(_ caminhos: [String]) {
    guard let caminho = caminhos.first(where: { FileManager.default.fileExists(atPath: $0) }) else { return }
    NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: caminho)])
}

func copiarCaminhos(_ caminhos: [String]) {
    guard !caminhos.isEmpty else { return }
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(caminhos.map(exibirCaminho).joined(separator: "\n"), forType: .string)
}

struct ResumoLimpeza {
    let liberado: Int64
    let removidos: [String]
    let falhas: Int
    let cancelada: Bool
}

@MainActor
final class Modelo: ObservableObject {
    @Published var itens: [Item] = []
    @Published var marcados: Set<String> = []
    @Published var erros: [String: String] = [:]
    @Published var avisos: [String] = []
    @Published var estadoDocker: EstadoDocker = .naoInstalado
    @Published var ocupado: String? = nil
    @Published var medindo = false
    @Published var limpando = false
    @Published var cancelamentoSolicitado = false
    @Published var progressoLimpeza: Double = 0
    @Published var livre: Int64 = 0
    @Published var disco: Int64 = 0
    @Published var resumoLimpeza: ResumoLimpeza? = nil
    private var cancelamentoAtual: Cancelamento?

    var selecionados: [Item] { itens.filter { marcados.contains($0.id) } }
    var total: Int64 { selecionados.reduce(0) { $0 + ($1.bytes ?? 0) } }
    var limpaveis: [Item] { itens.filter { !$0.revisar } }
    var revisaoItens: [Item] { itens.filter(\.revisar) }
    var liberavel: Int64 { limpaveis.reduce(0) { $0 + ($1.bytes ?? 0) } }
    var temSemPermissao: Bool { itens.contains { !$0.revisar && $0.bytes == nil } }
    var semPermissaoCount: Int { itens.filter { !$0.revisar && $0.bytes == nil }.count }
    var categoriasSelecionadas: Int {
        let grupos = Set(selecionados.map(\.grupo))
        return grupos.count
    }

    private func selecionavel(_ item: Item) -> Bool {
        !item.revisar && item.bytes != nil && appsAbertos(item.apps).isEmpty
    }

    private func atualizarDisco() {
        if let v = try? URL(fileURLWithPath: home).resourceValues(
            forKeys: [.volumeAvailableCapacityForImportantUsageKey, .volumeTotalCapacityKey]),
           let capacidade = v.volumeTotalCapacity, capacidade > 0 {
            livre = v.volumeAvailableCapacityForImportantUsage ?? 0
            disco = Int64(capacidade)
        } else {
            livre = 0
            disco = 0
        }
    }

    func atualizar() async {
        guard !limpando, !medindo else { return }
        medindo = true
        ocupado = "Medindo…"
        resumoLimpeza = nil
        erros = [:]
        let anteriores = marcados
        itens = []
        avisos = []
        marcados = []
        estadoDocker = .naoInstalado
        atualizarDisco()

        let r = await Task.detached(priority: .userInitiated) {
            varrer { parciais in
                Task { @MainActor [weak self] in
                    guard let self, self.medindo else { return }
                    if parciais.count >= self.itens.count {
                        self.itens = parciais
                    }
                }
            }
        }.value

        itens = r.itens
        avisos = r.avisos
        estadoDocker = r.estadoDocker
        marcados = Set(r.itens.filter { selecionavel($0) && anteriores.contains($0.id) }.map(\.id))
        atualizarDisco()
        ocupado = nil
        medindo = false
    }

    func limpar() async {
        guard !limpando, !medindo else { return }
        let alvos = selecionados
        guard !alvos.isEmpty else { return }
        erros = [:]
        resumoLimpeza = nil
        cancelamentoSolicitado = false
        progressoLimpeza = 0
        let cancelamento = Cancelamento()
        cancelamentoAtual = cancelamento
        limpando = true

        var removidos: [String] = []
        var liberado: Int64 = 0
        var falhas = 0
        var cancelada = false

        defer {
            cancelamentoAtual = nil
            limpando = false
            ocupado = nil
            cancelamentoSolicitado = false
        }

        for (indice, item) in alvos.enumerated() {
            if cancelamento.cancelado {
                cancelada = true
                break
            }
            ocupado = "Limpando \(indice + 1) de \(alvos.count): \(item.nome)…"
            do {
                try await Task.detached(priority: .userInitiated) {
                    try executar(item, cancelamento: cancelamento)
                }.value
                marcados.remove(item.id)
                itens.removeAll { $0.id == item.id }
                removidos.append(item.nome)
                liberado += item.bytes ?? 0
            } catch is OperacaoCancelada {
                cancelada = true
                break
            } catch {
                erros[item.id] = error.localizedDescription
                falhas += 1
            }
            progressoLimpeza = Double(indice + 1) / Double(alvos.count)
        }

        if cancelamento.cancelado { cancelada = true }
        atualizarDisco()
        resumoLimpeza = ResumoLimpeza(liberado: liberado, removidos: removidos,
                                      falhas: falhas, cancelada: cancelada)
    }

    func cancelarLimpeza() {
        guard limpando else { return }
        cancelamentoSolicitado = true
        cancelamentoAtual?.cancelar()
    }
}
