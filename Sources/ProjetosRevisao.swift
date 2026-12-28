import SwiftUI

struct RevisaoProjetosView: View {
    @ObservedObject var modelo: ModeloProjetos
    @Binding var confirmando: Bool
    @State private var candidatos: [ArtefatoProjeto] = []
    @State private var selecionados: Set<String> = []
    @State private var inicializado = false

    private var grupos: [GrupoProjetos] {
        agruparProjetos(candidatos)
    }

    private var quantidadeSelecionada: Int {
        candidatos.filter { selecionados.contains($0.id) }.count
    }

    private var totalSelecionado: Int64 {
        candidatos.filter { selecionados.contains($0.id) }.reduce(0) { $0 + ($1.bytes ?? 0) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 5) {
                Text("Revisar exclusão permanente")
                    .font(.faxina(18, peso: .bold, relativo: .title3))
                    .foregroundStyle(Tema.texto)
                Text("Desmarque o que quiser manter. \(quantidadeSelecionada) \(quantidadeSelecionada == 1 ? "item será apagado" : "itens serão apagados") permanentemente (\(formatar(totalSelecionado))).")
                    .font(.faxinaLegenda)
                    .foregroundStyle(Tema.textoSecundario)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if grupos.isEmpty {
                Text("Nenhum item selecionado.")
                    .font(.faxinaCorpo)
                    .foregroundStyle(Tema.textoSecundario)
                    .frame(maxWidth: .infinity, minHeight: 80)
                    .cartao(10)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(grupos) { grupo in
                            VStack(alignment: .leading, spacing: 6) {
                                HStack(spacing: 6) {
                                    Image(systemName: "folder.fill")
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundStyle(Tema.roxo)
                                    Text(grupo.projeto)
                                        .font(.faxinaCorpoMedio)
                                        .foregroundStyle(Tema.texto)
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                    Spacer()
                                    Text(formatar(grupo.itens.filter { selecionados.contains($0.id) }
                                        .reduce(0) { $0 + ($1.bytes ?? 0) }))
                                        .font(.faxinaLegendaMedio)
                                        .foregroundStyle(Tema.textoSecundario)
                                }
                                .padding(.horizontal, 2)

                                VStack(spacing: 0) {
                                    ForEach(Array(grupo.itens.enumerated()), id: \.element.id) { entrada in
                                        if entrada.offset > 0 {
                                            Rectangle()
                                                .fill(Tema.borda.opacity(0.5))
                                                .frame(height: 1)
                                                .padding(.horizontal, 12)
                                        }
                                        linhaRevisao(entrada.element)
                                    }
                                }
                                .cartao(10)
                            }
                        }
                    }
                    .padding(12)
                }
                .frame(maxHeight: 340)
                .cartao(10)
            }

            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Tema.laranja)
                Text("A exclusão é permanente e não envia nada para a Lixeira. Feche os projetos/ferramentas que estejam usando os arquivos antes de continuar.")
                    .font(.faxinaLegenda)
                    .foregroundStyle(Tema.textoSecundario)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 10) {
                Spacer()
                Button("Cancelar") {
                    confirmando = false
                }
                .buttonStyle(BotaoSecundario())
                .keyboardShortcut(.cancelAction)

                Button("Apagar permanentemente (\(quantidadeSelecionada))") {
                    confirmar()
                }
                .buttonStyle(BotaoPrimario(cor: Tema.vermelho))
                .disabled(quantidadeSelecionada == 0)
            }
        }
        .padding(22)
        .frame(width: 600)
        .background(Tema.fundo)
        .onAppear {
            guard !inicializado else { return }
            candidatos = modelo.selecionados
            selecionados = Set(candidatos.map(\.id))
            inicializado = true
        }
    }

    private func linhaRevisao(_ item: ArtefatoProjeto) -> some View {
        let marcado = selecionados.contains(item.id)
        let existe = item.caminhos.contains { FileManager.default.fileExists(atPath: $0) }
        return HStack(alignment: .center, spacing: 10) {
            Button {
                if marcado {
                    selecionados.remove(item.id)
                } else {
                    selecionados.insert(item.id)
                }
            } label: {
                CaixaMarcar(marcado: marcado, habilitado: true)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(marcado ? "Manter \(item.nome)" : "Incluir \(item.nome) na exclusão")

            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 6) {
                    Text(item.nome)
                        .font(.faxinaCorpoMedio)
                        .foregroundStyle(marcado ? Tema.texto : Tema.textoSecundario)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Text(item.tipo)
                        .font(.faxina(10.5, peso: .regular, relativo: .caption2))
                        .foregroundStyle(Tema.textoTerciario)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Tema.cartaoHover, in: Capsule())
                }
                Text(exibirCaminho(item.caminho))
                    .font(.faxina(10.5, peso: .regular, relativo: .caption2))
                    .foregroundStyle(Tema.textoTerciario)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(item.caminho)
                if !item.seguro || item.projeto.contains("global") {
                    Text(item.detalhe)
                        .font(.faxinaLegenda)
                        .foregroundStyle(Tema.laranja)
                        .lineLimit(2)
                }
            }
            Spacer(minLength: 8)
            Text(item.bytes.map { formatar($0) } ?? "—")
                .font(.faxinaLegendaMedio)
                .monospacedDigit()
                .foregroundStyle(marcado ? Tema.texto : Tema.textoSecundario)
            Button("Revelar") { revelarNoFinder(item.caminhos) }
                .buttonStyle(BotaoDiscreto())
                .disabled(!existe)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .opacity(marcado ? 1 : 0.5)
    }

    private func confirmar() {
        modelo.marcados = selecionados
        confirmando = false
        Task { await modelo.limpar() }
    }
}
