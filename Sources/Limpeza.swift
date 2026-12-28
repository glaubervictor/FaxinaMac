import SwiftUI

enum OrdemItens: String, CaseIterable, Identifiable {
    case tamanho = "Tamanho"
    case nome = "Nome"
    var id: Self { self }
}

struct CaixaMarcar: View {
    let marcado: Bool
    var habilitado = true

    var body: some View {
        ZStack {
            if marcado {
                RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                    .fill(Tema.azul)
                Image(systemName: "checkmark")
                    .font(.system(size: 10, weight: .heavy))
                    .foregroundStyle(.white)
            } else {
                RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                    .stroke(Tema.textoTerciario, lineWidth: 1.4)
            }
        }
        .frame(width: 18, height: 18)
        .opacity(habilitado ? 1 : 0.35)
    }
}

struct ChipFiltro: ButtonStyle {
    let ativo: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.faxinaBotao)
            .foregroundStyle(ativo ? Color.white : Tema.texto)
            .padding(.horizontal, 15)
            .padding(.vertical, 8)
            .background(ativo ? Tema.azul : Tema.cartao,
                        in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .opacity(configuration.isPressed ? 0.8 : 1)
            .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
    }
}

struct Controles: View {
    @Binding var busca: String
    @Binding var soSelecionaveis: Bool
    @Binding var ordem: OrdemItens

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Tema.textoSecundario)
                TextField("Buscar item", text: $busca)
                    .textFieldStyle(.plain)
                    .font(.faxinaCorpo)
                    .foregroundStyle(Tema.texto)
                    .accessibilityLabel("Buscar itens")
                if !busca.isEmpty {
                    Button { busca = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(Tema.textoSecundario)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Limpar busca")
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(Tema.cartao, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(Tema.borda.opacity(0.55), lineWidth: 1)
            )

            HStack(spacing: 8) {
                Button("Todos") { soSelecionaveis = false }
                    .buttonStyle(ChipFiltro(ativo: !soSelecionaveis))
                    .recebeCliqueNaAtivacao()
                    .accessibilityAddTraits(!soSelecionaveis ? .isSelected : [])
                Button("Só selecionáveis") { soSelecionaveis = true }
                    .buttonStyle(ChipFiltro(ativo: soSelecionaveis))
                    .recebeCliqueNaAtivacao()
                    .accessibilityAddTraits(soSelecionaveis ? .isSelected : [])

                Spacer()

                Menu {
                    ForEach(OrdemItens.allCases) { opcao in
                        Button {
                            ordem = opcao
                        } label: {
                            if ordem == opcao {
                                Label(opcao.rawValue, systemImage: "checkmark")
                            } else {
                                Text(opcao.rawValue)
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.up.arrow.down")
                            .font(.system(size: 11, weight: .semibold))
                        Text("Ordenar: \(ordem.rawValue)")
                            .font(.faxinaBotao)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 9, weight: .bold))
                    }
                    .foregroundStyle(Tema.texto)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Tema.cartao, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .help("Ordenar itens")
            }
        }
    }
}

struct LimpezaView: View {
    @ObservedObject var modelo: Modelo
    @State private var busca = ""
    @State private var soSelecionaveis = false
    @State private var ordem: OrdemItens = .tamanho
    @State private var recolhidas: Set<String> = []
    @State private var confirmando = false
    @State private var cienteIrreversivel = false

    private var subtituloTotal: String {
        if modelo.marcados.isEmpty { return "Nenhum item selecionado" }
        let itens = modelo.marcados.count
        let cats = modelo.categoriasSelecionadas
        let rotulo = cats == 1 ? "categoria selecionada" : "categorias selecionadas"
        return "\(itens) \(itens == 1 ? "item" : "itens") em \(cats) \(rotulo)"
    }

    private func itensFiltrados(_ categoria: Categoria) -> [Item] {
        guard categoria.nome != "Revisar manualmente" else { return [] }
        let termo = busca.trimmingCharacters(in: .whitespacesAndNewlines)
        var lista = modelo.itens.filter { $0.grupo == categoria.nome && !$0.revisar }
        if !termo.isEmpty {
            lista = lista.filter { item in
                item.nome.localizedCaseInsensitiveContains(termo)
                    || item.detalhe.localizedCaseInsensitiveContains(termo)
                    || item.caminhos.contains { exibirCaminho($0).localizedCaseInsensitiveContains(termo) }
            }
        }
        if soSelecionaveis {
            lista = lista.filter(selecionavel)
        }
        switch ordem {
        case .tamanho:
            lista.sort { ($0.bytes ?? 0) > ($1.bytes ?? 0) }
        case .nome:
            lista.sort { $0.nome.localizedStandardCompare($1.nome) == .orderedAscending }
        }
        return lista
    }

    private var temVisiveis: Bool {
        categorias.contains { !itensFiltrados($0).isEmpty }
    }

    private var errosAvulsos: [(id: String, mensagem: String)] {
        modelo.erros
            .filter { entrada in !modelo.itens.contains { $0.id == entrada.key } }
            .map { (id: $0.key, mensagem: $0.value) }
            .sorted { $0.id < $1.id }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                cabecalhoTotal

                if let resumo = modelo.resumoLimpeza {
                    ResumoLimpezaView(resumo: resumo) { modelo.resumoLimpeza = nil }
                }

                if modelo.limpando {
                    progressoLimpeza
                }

                if modelo.temSemPermissao {
                    BannerPermissao()
                }

                ForEach(modelo.avisos, id: \.self) { aviso in
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Tema.laranja)
                        Text(aviso)
                            .font(.faxinaLegenda)
                            .foregroundStyle(Tema.laranja)
                        Spacer()
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .cartao(10)
                }

                ForEach(errosAvulsos, id: \.id) { erro in
                    HStack(spacing: 8) {
                        Image(systemName: "xmark.octagon.fill")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Tema.vermelho)
                        Text("\(erro.id): \(erro.mensagem)")
                            .font(.faxinaLegenda)
                            .foregroundStyle(Tema.vermelho)
                        Spacer()
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .cartao(10)
                }

                Controles(busca: $busca, soSelecionaveis: $soSelecionaveis, ordem: $ordem)

                if !temVisiveis {
                    if modelo.medindo {
                        EstadoVazio(icone: "arrow.triangle.2.circlepath",
                                    titulo: "Medindo seu Mac…",
                                    detalhe: "Os itens aparecem aqui conforme são analisados.")
                    } else {
                        EstadoVazio(icone: "magnifyingglass",
                                    titulo: "Nenhum item encontrado",
                                    detalhe: "Tente outro termo ou desative o filtro “Só selecionáveis”.")
                    }
                }

                ForEach(categorias, id: \.nome) { categoria in
                    let doGrupo = itensFiltrados(categoria)
                    if !doGrupo.isEmpty {
                        GrupoLimpeza(modelo: modelo, categoria: categoria, itens: doGrupo,
                                     recolhidas: $recolhidas)
                    }
                }
            }
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 32)
            .padding(.top, 18)
            .padding(.bottom, 32)
        }
        .defaultScrollAnchor(.top)
        .sheet(isPresented: $confirmando) {
            ConfirmacaoView(modelo: modelo, confirmando: $confirmando,
                            cienteIrreversivel: $cienteIrreversivel)
                .preferredColorScheme(.dark)
        }
    }

    private var cabecalhoTotal: some View {
        VStack(spacing: 6) {
            Text(formatar(modelo.total))
                .font(.faxina(34, peso: .bold, relativo: .largeTitle))
                .foregroundStyle(Tema.texto)
            Text(subtituloTotal)
                .font(.faxinaCorpo)
                .foregroundStyle(Tema.textoSecundario)
            if !modelo.limpando {
                Button("Limpar…") {
                    cienteIrreversivel = false
                    confirmando = true
                }
                .buttonStyle(BotaoPrimario())
                .disabled(modelo.marcados.isEmpty || modelo.medindo)
                .keyboardShortcut(.return, modifiers: .command)
                .padding(.top, 8)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var progressoLimpeza: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text("Limpando…")
                    .font(.faxinaCorpoMedio)
                    .foregroundStyle(Tema.texto)
                Spacer()
                Text("\(Int((modelo.progressoLimpeza * 100).rounded()))%")
                    .font(.faxinaLegendaMedio)
                    .foregroundStyle(Tema.textoSecundario)
            }
            BarraProgresso(valor: modelo.progressoLimpeza, cor: Tema.azul)
            HStack(spacing: 10) {
                Text(modelo.ocupado ?? "Limpando…")
                    .font(.faxinaLegenda)
                    .foregroundStyle(Tema.textoSecundario)
                    .lineLimit(1)
                Spacer()
                Button(modelo.cancelamentoSolicitado ? "Cancelando…" : "Cancelar limpeza") {
                    modelo.cancelarLimpeza()
                }
                .buttonStyle(BotaoSecundario())
                .disabled(modelo.cancelamentoSolicitado)
            }
        }
        .padding(14)
        .cartao(12)
    }
}

struct GrupoLimpeza: View {
    @ObservedObject var modelo: Modelo
    let categoria: Categoria
    let itens: [Item]
    @Binding var recolhidas: Set<String>

    var body: some View {
        let seguros = itens.filter {
            !$0.irreversivel && $0.bytes != nil && appsAbertos($0.apps).isEmpty
        }.map(\.id)
        let todos = !seguros.isEmpty && seguros.allSatisfy(modelo.marcados.contains)
        let fechado = recolhidas.contains(categoria.nome)
        let total = itens.reduce(Int64(0)) { $0 + ($1.bytes ?? 0) }

        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 7) {
                Button {
                    if fechado { recolhidas.remove(categoria.nome) } else { recolhidas.insert(categoria.nome) }
                } label: {
                    Image(systemName: fechado ? "chevron.right" : "chevron.down")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(Tema.textoSecundario)
                        .frame(width: 18, height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(fechado ? "Expandir \(categoria.nome)" : "Recolher \(categoria.nome)")

                Text(categoria.nome)
                    .font(.faxinaSecao)
                    .foregroundStyle(Tema.texto)
                Text(formatar(total))
                    .font(.faxinaLegenda)
                    .foregroundStyle(Tema.textoSecundario)
                Spacer()
                if !seguros.isEmpty, !fechado, !modelo.limpando, !modelo.medindo {
                    Button(todos ? "Desmarcar" : "Marcar tudo") {
                        if todos {
                            modelo.marcados.subtract(seguros)
                        } else {
                            modelo.marcados.formUnion(seguros)
                        }
                    }
                    .buttonStyle(BotaoDiscreto())
                }
            }
            .padding(.horizontal, 2)

            if !fechado {
                VStack(spacing: 0) {
                    ForEach(Array(itens.enumerated()), id: \.element.id) { entrada in
                        if entrada.offset > 0 {
                            Rectangle()
                                .fill(Tema.borda.opacity(0.5))
                                .frame(height: 1)
                                .padding(.horizontal, 14)
                        }
                        LinhaLimpeza(modelo: modelo, item: entrada.element, categoria: categoria)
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

struct LinhaLimpeza: View {
    @ObservedObject var modelo: Modelo
    let item: Item
    let categoria: Categoria
    @State private var hover = false

    private var abertos: [String] { appsAbertos(item.apps) }
    private var bloqueado: Bool { item.bytes == nil || !abertos.isEmpty }
    private var marcado: Bool { modelo.marcados.contains(item.id) }
    private var desabilitado: Bool { bloqueado || modelo.limpando || modelo.medindo }

    var body: some View {
        Button {
            guard !desabilitado else { return }
            if marcado {
                modelo.marcados.remove(item.id)
            } else {
                modelo.marcados.insert(item.id)
            }
        } label: {
            HStack(alignment: .center, spacing: 12) {
                Image(systemName: item.icone.isEmpty ? categoria.icone : item.icone)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(bloqueado ? Tema.textoTerciario : Tema.textoSecundario)
                    .frame(width: 22)
                textos
                Spacer(minLength: 10)
                VStack(alignment: .trailing, spacing: 3) {
                    Text(item.bytes.map { (item.parcial ? "até " : "") + formatar($0) } ?? "sem permissão")
                        .font(.faxinaNumeroMedio)
                        .monospacedDigit()
                        .foregroundStyle(bloqueado ? Tema.textoSecundario : Tema.texto)
                        .lineLimit(1)
                    if item.bytes == nil {
                        Text("Sem acesso")
                            .font(.faxinaLegenda)
                            .foregroundStyle(Tema.laranja)
                    } else if !abertos.isEmpty {
                        Text("Em uso")
                            .font(.faxinaLegenda)
                            .foregroundStyle(Tema.laranja)
                    }
                }
                CaixaMarcar(marcado: marcado, habilitado: !bloqueado && !modelo.limpando && !modelo.medindo)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(hover && !desabilitado ? Tema.cartaoHover.opacity(0.4) : Color.clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(desabilitado)
        .accessibilityAddTraits(marcado ? .isSelected : [])
        .onHover { hover = $0 }
        .contextMenu {
            if !item.irreversivel, !item.caminhos.isEmpty {
                Button("Revelar no Finder") { revelarNoFinder(item.caminhos) }
            }
            if !item.caminhos.isEmpty {
                Button("Copiar caminho") { copiarCaminhos(item.caminhos) }
            }
        }
    }

    private var textos: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 5) {
                Text(item.nome)
                    .font(.faxina(13.5, peso: .medium))
                    .foregroundStyle(bloqueado ? Tema.textoSecundario : Tema.texto)
                    .lineLimit(1)
                    .truncationMode(.middle)
                if item.irreversivel {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Tema.laranja)
                        .help("Não dá para recuperar")
                }
            }
            if !item.detalhe.isEmpty {
                Text(item.detalhe)
                    .font(.faxinaLegenda)
                    .foregroundStyle(Tema.textoSecundario)
                    .lineLimit(1)
            }
            if !item.caminhos.isEmpty {
                Text(item.caminhos.map(exibirCaminho).joined(separator: " · "))
                    .font(.faxina(10.5, peso: .regular, relativo: .caption2))
                    .foregroundStyle(Tema.textoTerciario)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(item.caminhos.map(exibirCaminho).joined(separator: "\n"))
            }
            if !abertos.isEmpty {
                Text("Feche \(abertos.joined(separator: ", ")) e atualize")
                    .font(.faxinaLegenda)
                    .foregroundStyle(Tema.laranja)
            }
            if let erro = modelo.erros[item.id] {
                Text(erro)
                    .font(.faxinaLegenda)
                    .foregroundStyle(Tema.vermelho)
                    .lineLimit(2)
            }
        }
    }
}
