import SwiftUI
import Foundation

@MainActor
final class ModeloProjetos: ObservableObject {
    @Published var raiz: String?
    @Published var itens: [ArtefatoProjeto] = []
    @Published var marcados: Set<String> = []
    @Published var erros: [String: String] = [:]
    @Published var avisos: [String] = []
    @Published var ocupado: String? = nil
    @Published var medindo = false
    @Published var limpando = false
    @Published var cancelamentoSolicitado = false
    @Published var progressoLimpeza: Double = 0
    @Published var resumoLimpeza: ResumoLimpeza? = nil

    private let chaveRaiz = "faxina.projetos.raiz"
    private var cancelamentoAtual: Cancelamento?
    private var cancelamentoVarredura: Cancelamento?
    private var raizAnalisada: String?

    init() {
        if let salva = UserDefaults.standard.string(forKey: chaveRaiz) {
            let resolvida = caminhoCanonico(salva)
            var isDir: ObjCBool = false
            if resolvida != "/",
               FileManager.default.fileExists(atPath: resolvida, isDirectory: &isDir),
               isDir.boolValue {
                raiz = resolvida
            }
        }
    }

    var selecionados: [ArtefatoProjeto] {
        itens.filter { marcados.contains($0.id) }
    }

    var total: Int64 {
        selecionados.reduce(0) { $0 + ($1.bytes ?? 0) }
    }

    var segurosMarcaveis: [ArtefatoProjeto] {
        itens.filter { $0.seguro && $0.bytes != nil }
    }

    func definirRaiz(_ caminho: String) {
        guard !limpando, !medindo else { return }
        let resolvida = caminhoCanonico(caminho)
        var isDir: ObjCBool = false
        guard resolvida != "/",
              FileManager.default.fileExists(atPath: resolvida, isDirectory: &isDir),
              isDir.boolValue else {
            avisos = ["Escolha uma pasta de projetos válida."]
            return
        }
        raiz = resolvida
        raizAnalisada = nil
        UserDefaults.standard.set(resolvida, forKey: chaveRaiz)
        itens = []
        marcados = []
        erros = [:]
        avisos = []
        resumoLimpeza = nil
        Task { await atualizar() }
    }

    func atualizarSeNecessario() async {
        guard let atual = raiz, raizAnalisada != atual, !medindo, !limpando else { return }
        await atualizar()
    }

    func atualizar() async {
        guard !limpando, !medindo, let atual = raiz else { return }
        medindo = true
        ocupado = "Analisando projetos…"
        resumoLimpeza = nil
        erros = [:]
        avisos = []
        let anteriores = marcados
        itens = []
        marcados = []

        let token = Cancelamento()
        cancelamentoVarredura = token
        ocupado = "Analisando projetos…"

        let r = await Task.detached(priority: .userInitiated) {
            varrerProjetos(raiz: atual, progresso: { parciais in
                Task { @MainActor [weak self] in
                    guard let self, self.medindo else { return }
                    if parciais.count >= self.itens.count {
                        self.itens = parciais
                    }
                }
            }, cancelamento: token)
        }.value

        itens = r.itens
        avisos = r.avisos
        if r.cancelada {
            avisos.append("Varredura cancelada.")
        }
        marcados = Set(r.itens.filter { $0.bytes != nil && anteriores.contains($0.id) }.map(\.id))
        raizAnalisada = atual
        ocupado = nil
        cancelamentoVarredura = nil
        medindo = false
    }

    func cancelarVarredura() {
        guard medindo else { return }
        cancelamentoVarredura?.cancelar()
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
            ocupado = "Apagando \(indice + 1) de \(alvos.count): \(item.nome)…"
            do {
                try await Task.detached(priority: .userInitiated) {
                    try apagar(item.caminhos, aPropriaPasta: item.aPropriaPasta,
                               cancelamento: cancelamento, raiz: item.raiz)
                }.value
                marcados.remove(item.id)
                itens.removeAll { $0.id == item.id }
                removidos.append("\(item.projeto)/\(item.nome)")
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
        resumoLimpeza = ResumoLimpeza(liberado: liberado, removidos: removidos,
                                      falhas: falhas, cancelada: cancelada)
    }

    func cancelarLimpeza() {
        guard limpando else { return }
        cancelamentoSolicitado = true
        cancelamentoAtual?.cancelar()
    }
}
