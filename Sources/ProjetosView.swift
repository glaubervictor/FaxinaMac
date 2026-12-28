import SwiftUI
import AppKit

struct GrupoProjetos: Identifiable {
    let projeto: String
    let itens: [ArtefatoProjeto]
    var id: String { projeto }

    var total: Int64 {
        itens.reduce(0) { $0 + ($1.bytes ?? 0) }
    }
}

func agruparProjetos(_ itens: [ArtefatoProjeto]) -> [GrupoProjetos] {
    let agrupados = Dictionary(grouping: itens, by: \.projeto)
    return agrupados.keys
        .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
        .map { projeto in
            let lista = (agrupados[projeto] ?? []).sorted { a, b in
                let ba = a.bytes ?? 0
                let bb = b.bytes ?? 0
                if ba != bb { return ba > bb }
                return a.nome.localizedCaseInsensitiveCompare(b.nome) == .orderedAscending
            }
            return GrupoProjetos(projeto: projeto, itens: lista)
        }
}

struct ProjetosView: View {
    @ObservedObject var modelo: ModeloProjetos
    @State private var busca = ""
    @State private var confirmando = false
    @State private var recolhidos: Set<String> = []

    private var subtituloTotal: String {
        let selecionados = modelo.selecionados
        if selecionados.isEmpty { return "Nenhum item selecionado" }
        let itens = selecionados.count
        let projetos = Set(selecionados.map(\.projeto)).count
        let rotulo = projetos == 1 ? "projeto" : "projetos"
        return "\(itens) \(itens == 1 ? "artefato" : "artefatos") em \(projetos) \(rotulo)"
    }

    private var itensFiltrados: [ArtefatoProjeto] {
        let termo = busca.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !termo.isEmpty else { return modelo.itens }
        return modelo.itens.filter { item in
            item.nome.localizedCaseInsensitiveContains(termo)
                || item.projeto.localizedCaseInsensitiveContains(termo)
                || item.tipo.localizedCaseInsensitiveContains(termo)
                || item.detalhe.localizedCaseInsensitiveContains(termo)
                || exibirCaminho(item.caminho).localizedCaseInsensitiveContains(termo)
        }
    }

    private var grupos: [GrupoProjetos] {
        agruparProjetos(itensFiltrados)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if modelo.raiz == nil {
                    estadoInicial
                } else {
                    barraPasta
                    explicacaoProjetos

                    if let resumo = modelo.resumoLimpeza {
                        ResumoLimpezaView(resumo: resumo) { modelo.resumoLimpeza = nil }
                    }

                    if modelo.limpando {
                        progressoLimpeza
                    }

                    if modelo.medindo {
                        progressoVarredura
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

                    cabecalhoTotal
                    controles

                    if !modelo.medindo && itensFiltrados.isEmpty {
                        if busca.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            EstadoVazio(icone: "folder",
                                        titulo: "Nenhum artefato encontrado",
                                        detalhe: "Não encontramos node_modules, builds ou caches nesta pasta.")
                        } else {
                            EstadoVazio(icone: "magnifyingglass",
                                        titulo: "Nenhum item encontrado",
                                        detalhe: "Tente outro termo de busca.")
                        }
                    }

                    ForEach(grupos) { grupo in
                        GrupoProjetosView(modelo: modelo, grupo: grupo, recolhidos: $recolhidos)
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
        .task { await modelo.atualizarSeNecessario() }
        .sheet(isPresented: $confirmando) {
            RevisaoProjetosView(modelo: modelo, confirmando: $confirmando)
                .preferredColorScheme(.dark)
        }
    }

    private var estadoInicial: some View {
        VStack(spacing: 16) {
            EstadoVazio(icone: "folder.badge.plus",
                        titulo: "Escolha uma pasta de projetos",
                        detalhe: "Encontra node_modules, builds e caches regeneráveis nos seus projetos. Nada é apagado sem revisão.")
            Button("Escolher pasta de projetos…") { escolherPasta() }
                .buttonStyle(BotaoPrimario())
        }
    }

    private var explicacaoProjetos: some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: "info.circle.fill")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Tema.roxo)
            Text("O FaxinaMac varre os projetos em busca de node_modules, builds (.NET, Rust, Java, Flutter, Swift), caches (Python, Go) e outros artefatos regeneráveis. A exclusão é permanente e sempre passa por revisão.")
                .font(.faxinaLegenda)
                .foregroundStyle(Tema.textoSecundario)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 4)
    }

    private var barraPasta: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: "folder.fill")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Tema.roxo)
            VStack(alignment: .leading, spacing: 2) {
                Text("Pasta de projetos")
                    .font(.faxinaLegendaMedio)
                    .foregroundStyle(Tema.textoSecundario)
                Text(exibirCaminho(modelo.raiz ?? ""))
                    .font(.faxinaCorpoMedio)
                    .foregroundStyle(Tema.texto)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(modelo.raiz ?? "")
            }
            Spacer(minLength: 10)
            Button("Trocar pasta…") { escolherPasta() }
                .buttonStyle(BotaoSecundario())
                .disabled(modelo.medindo || modelo.limpando)
        }
        .padding(14)
        .cartao(12)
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
                    confirmando = true
                }
                .buttonStyle(BotaoPrimario())
                .disabled(modelo.selecionados.isEmpty || modelo.medindo || modelo.limpando)
                .keyboardShortcut(.return, modifiers: .command)
                .padding(.top, 8)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var controles: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Tema.textoSecundario)
                TextField("Buscar artefato ou projeto", text: $busca)
                    .textFieldStyle(.plain)
                    .font(.faxinaCorpo)
                    .foregroundStyle(Tema.texto)
                    .accessibilityLabel("Buscar artefatos")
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

            HStack(alignment: .center, spacing: 10) {
                let seguros = modelo.segurosMarcaveis
                let todos = !seguros.isEmpty && seguros.allSatisfy { modelo.marcados.contains($0.id) }
                Button(todos ? "Desmarcar seguros" : "Marcar tudo") {
                    if todos {
                        modelo.marcados.subtract(seguros.map(\.id))
                    } else {
                        modelo.marcados.formUnion(seguros.map(\.id))
                    }
                }
                .buttonStyle(BotaoSecundario())
                .disabled(seguros.isEmpty || modelo.medindo || modelo.limpando)

                Text("“Marcar tudo” inclui só itens seguros; dist, build/out ambíguo e .venv ficam para revisão manual.")
                    .font(.faxinaLegenda)
                    .foregroundStyle(Tema.textoSecundario)
                    .lineLimit(2)
                Spacer(minLength: 0)
            }
        }
    }

    private var progressoVarredura: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Analisando projetos…")
                    .font(.faxinaCorpoMedio)
                    .foregroundStyle(Tema.texto)
                Spacer()
                Text("\(modelo.itens.count) encontrados")
                    .font(.faxinaLegendaMedio)
                    .foregroundStyle(Tema.textoSecundario)
            }
            HStack(spacing: 10) {
                Text("Procurando node_modules, builds e caches…")
                    .font(.faxinaLegenda)
                    .foregroundStyle(Tema.textoSecundario)
                    .lineLimit(1)
                Spacer()
                Button("Cancelar") { modelo.cancelarVarredura() }
                    .buttonStyle(BotaoSecundario())
            }
        }
        .padding(14)
        .cartao(12)
    }

    private var progressoLimpeza: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text("Apagando…")
                    .font(.faxinaCorpoMedio)
                    .foregroundStyle(Tema.texto)
                Spacer()
                Text("\(Int((modelo.progressoLimpeza * 100).rounded()))%")
                    .font(.faxinaLegendaMedio)
                    .foregroundStyle(Tema.textoSecundario)
            }
            BarraProgresso(valor: modelo.progressoLimpeza, cor: Tema.vermelho)
            HStack(spacing: 10) {
                Text(modelo.ocupado ?? "Apagando…")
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

    private func escolherPasta() {
        let painel = NSOpenPanel()
        painel.canChooseDirectories = true
        painel.canChooseFiles = false
        painel.allowsMultipleSelection = false
        painel.canCreateDirectories = true
        painel.prompt = "Escolher"
        painel.message = "Escolha a pasta onde ficam seus projetos"
        painel.directoryURL = modelo.raiz.map { URL(fileURLWithPath: $0) } ?? URL(fileURLWithPath: home)
        if painel.runModal() == .OK, let url = painel.url {
            modelo.definirRaiz(url.path)
        }
    }
}

struct GrupoProjetosView: View {
    @ObservedObject var modelo: ModeloProjetos
    let grupo: GrupoProjetos
    @Binding var recolhidos: Set<String>

    var body: some View {
        let seguros = grupo.itens.filter { $0.seguro && $0.bytes != nil }.map(\.id)
        let todos = !seguros.isEmpty && seguros.allSatisfy { modelo.marcados.contains($0) }
        let fechado = recolhidos.contains(grupo.projeto)

        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 7) {
                Button {
                    if fechado { recolhidos.remove(grupo.projeto) } else { recolhidos.insert(grupo.projeto) }
                } label: {
                    Image(systemName: fechado ? "chevron.right" : "chevron.down")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(Tema.textoSecundario)
                        .frame(width: 18, height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(fechado ? "Expandir \(grupo.projeto)" : "Recolher \(grupo.projeto)")

                Image(systemName: "folder.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Tema.roxo)
                Text(grupo.projeto)
                    .font(.faxinaSecao)
                    .foregroundStyle(Tema.texto)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(formatar(grupo.total))
                    .font(.faxinaLegenda)
                    .foregroundStyle(Tema.textoSecundario)
                Spacer()
                if !seguros.isEmpty, !fechado, !modelo.limpando, !modelo.medindo {
                    Button(todos ? "Desmarcar" : "Marcar seguros") {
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
                    ForEach(Array(grupo.itens.enumerated()), id: \.element.id) { entrada in
                        if entrada.offset > 0 {
                            Rectangle()
                                .fill(Tema.borda.opacity(0.5))
                                .frame(height: 1)
                                .padding(.horizontal, 14)
                        }
                        LinhaProjeto(modelo: modelo, item: entrada.element)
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

struct LinhaProjeto: View {
    @ObservedObject var modelo: ModeloProjetos
    let item: ArtefatoProjeto
    @State private var hover = false

    private var marcado: Bool { modelo.marcados.contains(item.id) }
    private var bloqueado: Bool { item.bytes == nil }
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
                Image(systemName: item.icone)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(bloqueado ? Tema.textoTerciario : Tema.textoSecundario)
                    .frame(width: 22)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(item.nome)
                            .font(.faxina(13.5, peso: .medium))
                            .foregroundStyle(bloqueado ? Tema.textoSecundario : Tema.texto)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Text(item.tipo)
                            .font(.faxina(10.5, peso: .regular, relativo: .caption2))
                            .foregroundStyle(Tema.textoTerciario)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Tema.cartaoHover, in: Capsule())
                    }
                    if !item.detalhe.isEmpty {
                        Text(item.detalhe)
                            .font(.faxinaLegenda)
                            .foregroundStyle(Tema.textoSecundario)
                            .lineLimit(2)
                    }
                    Text(exibirCaminho(item.caminho))
                        .font(.faxina(10.5, peso: .regular, relativo: .caption2))
                        .foregroundStyle(Tema.textoTerciario)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .help(item.caminho)
                    if let erro = modelo.erros[item.id] {
                        Text(erro)
                            .font(.faxinaLegenda)
                            .foregroundStyle(Tema.vermelho)
                            .lineLimit(2)
                    }
                }
                Spacer(minLength: 10)
                VStack(alignment: .trailing, spacing: 3) {
                    Text(item.bytes.map { formatar($0) } ?? "sem acesso")
                        .font(.faxinaNumeroMedio)
                        .monospacedDigit()
                        .foregroundStyle(bloqueado ? Tema.textoSecundario : Tema.texto)
                        .lineLimit(1)
                    if item.bytes == nil {
                        Text("Sem acesso")
                            .font(.faxinaLegenda)
                            .foregroundStyle(Tema.laranja)
                    } else if !item.seguro {
                        Text("Revisar")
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
            if item.caminhos.contains(where: { FileManager.default.fileExists(atPath: $0) }) {
                Button("Revelar no Finder") { revelarNoFinder(item.caminhos) }
            }
            Button("Copiar caminho") { copiarCaminhos(item.caminhos) }
        }
    }
}
