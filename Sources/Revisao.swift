import SwiftUI

struct RevisaoView: View {
    @ObservedObject var modelo: Modelo

    private var itens: [Item] {
        modelo.revisaoItens.sorted { ($0.bytes ?? 0) > ($1.bytes ?? 0) }
    }

    private var categoriaRevisao: Categoria {
        categorias.first { $0.nome == "Revisar manualmente" }
            ?? Categoria(nome: "Revisar manualmente", icone: "eye.fill", cor: 0xE07A5F)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                cabecalho

                if itens.isEmpty {
                    if modelo.medindo {
                        EstadoVazio(icone: "arrow.triangle.2.circlepath",
                                    titulo: "Medindo seu Mac…",
                                    detalhe: "Os dados para revisão manual aparecem aqui quando encontrados.")
                    } else {
                        EstadoVazio(icone: "eye.slash",
                                    titulo: "Nada para revisar manualmente",
                                    detalhe: "Backups de iPhone/iPad, Mail e Biblioteca de Fotos aparecem aqui quando existirem.")
                    }
                } else {
                    ForEach(categorias.filter { cat in itens.contains { $0.grupo == cat.nome } }, id: \.nome) { categoria in
                        let doGrupo = itens.filter { $0.grupo == categoria.nome }
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(alignment: .center, spacing: 7) {
                                Text(categoria.nome)
                                    .font(.faxinaSecao)
                                    .foregroundStyle(Tema.texto)
                                Text(formatar(doGrupo.reduce(Int64(0)) { $0 + ($1.bytes ?? 0) }))
                                    .font(.faxinaLegenda)
                                    .foregroundStyle(Tema.textoSecundario)
                            }
                            .padding(.horizontal, 2)

                            VStack(spacing: 0) {
                                ForEach(Array(doGrupo.enumerated()), id: \.element.id) { entrada in
                                    if entrada.offset > 0 {
                                        Rectangle()
                                            .fill(Tema.borda.opacity(0.5))
                                            .frame(height: 1)
                                            .padding(.horizontal, 14)
                                    }
                                    LinhaRevisao(item: entrada.element, categoria: categoria)
                                }
                            }
                            .background(Tema.cartao, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(Tema.borda.opacity(0.55), lineWidth: 1)
                            )
                        }
                    }
                }
            }
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 32)
            .padding(.top, 22)
            .padding(.bottom, 32)
        }
        .defaultScrollAnchor(.top)
    }

    private var cabecalho: some View {
        HStack(alignment: .top, spacing: 14) {
            Ladrilho(icone: "eye.fill", cor: Tema.ciano, lado: 40)
            VStack(alignment: .leading, spacing: 4) {
                Text("Dados que o FaxinaMac não apaga")
                    .font(.faxina(15, peso: .bold, relativo: .headline))
                    .foregroundStyle(Tema.texto)
                Text("Backups, Mail e Fotos podem conter arquivos importantes. Abra no Finder para revisar com calma e decida manualmente o que remover.")
                    .font(.faxinaCorpo)
                    .foregroundStyle(Tema.textoSecundario)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 10)
            if !itens.isEmpty {
                Text("\(itens.count) \(itens.count == 1 ? "local" : "locais")")
                    .font(.faxinaLegendaMedio)
                    .foregroundStyle(Tema.textoSecundario)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Tema.cartao, in: Capsule())
            }
        }
        .padding(18)
        .cartao(14)
    }
}

struct LinhaRevisao: View {
    let item: Item
    let categoria: Categoria
    @State private var hover = false

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: item.icone.isEmpty ? categoria.icone : item.icone)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Tema.textoSecundario)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.nome)
                    .font(.faxina(13.5, peso: .medium))
                    .foregroundStyle(Tema.texto)
                    .lineLimit(1)
                if !item.detalhe.isEmpty {
                    Text(item.detalhe)
                        .font(.faxinaLegenda)
                        .foregroundStyle(Tema.textoSecundario)
                        .lineLimit(2)
                }
                if !item.caminhos.isEmpty {
                    Text(item.caminhos.map(exibirCaminho).joined(separator: " · "))
                        .font(.faxina(10.5, peso: .regular, relativo: .caption2))
                        .foregroundStyle(Tema.textoTerciario)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .help(item.caminhos.map(exibirCaminho).joined(separator: "\n"))
                }
            }
            Spacer(minLength: 10)
            Text(item.bytes.map(formatar) ?? "sem permissão")
                .font(.faxinaNumeroMedio)
                .monospacedDigit()
                .foregroundStyle(item.bytes == nil ? Tema.textoSecundario : Tema.texto)
                .lineLimit(1)
            Button("Revelar") { revelarNoFinder(item.caminhos) }
                .buttonStyle(BotaoSecundario())
                .help("Abrir no Finder para revisar manualmente")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(hover ? Tema.cartaoHover.opacity(0.4) : Color.clear)
        .contentShape(Rectangle())
        .onHover { hover = $0 }
        .contextMenu {
            Button("Revelar no Finder") { revelarNoFinder(item.caminhos) }
            Button("Copiar caminho") { copiarCaminhos(item.caminhos) }
        }
    }
}
