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
    @Published var ocupado: String? = nil
    @Published var medindo = false
    @Published var limpando = false
    @Published var cancelamentoSolicitado = false
    @Published var livre: Int64 = 0
    @Published var disco: Int64 = 0
    @Published var resumoLimpeza: ResumoLimpeza? = nil
    private var cancelamentoAtual: Cancelamento?

    var selecionados: [Item] { itens.filter { marcados.contains($0.id) } }
    var total: Int64 { selecionados.reduce(0) { $0 + ($1.bytes ?? 0) } }
    var temSemPermissao: Bool { itens.contains { !$0.revisar && $0.bytes == nil } }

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
        }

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

extension Color {
    init(hex: UInt32) {
        self.init(red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

extension Color {
    // segue a aparência do sistema (claro/escuro)
    init(claro: UInt32, escuro: UInt32) {
        self.init(nsColor: NSColor(name: nil) { aparencia in
            NSColor(Color(hex: aparencia.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? escuro : claro))
        })
    }
}

private let azul = Color(claro: 0x2F5BFF, escuro: 0x4A70FF)
private let fundo = Color(claro: 0xFFFFFF, escuro: 0x141519)
private let cinzaFundo = Color(claro: 0xF7F7F8, escuro: 0x1D1F24)
private let cinzaBorda = Color(claro: 0xECECEF, escuro: 0x2D2F36)
private let cinzaTexto = Color(claro: 0x646973, escuro: 0x9BA1AE)
private let trilho = Color(claro: 0xE9EAEE, escuro: 0x33363E)
private let circulo = Color(claro: 0xC9CCD3, escuro: 0x4C505A)
private let tinta = Color(claro: 0x111216, escuro: 0xF2F3F5)

struct Ladrilho: View {
    let icone: String
    let cor: Color

    var body: some View {
        RoundedRectangle(cornerRadius: 11, style: .continuous)
            .fill(cor.gradient)
            .frame(width: 40, height: 40)
            .overlay(Image(systemName: icone).font(.system(size: 18, weight: .semibold)).foregroundStyle(.white))
    }
}

private func revelarNoFinder(_ caminhos: [String]) {
    guard let caminho = caminhos.first(where: { FileManager.default.fileExists(atPath: $0) }) else { return }
    NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: caminho)])
}

private func copiarCaminhos(_ caminhos: [String]) {
    guard !caminhos.isEmpty else { return }
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(caminhos.map(exibirCaminho).joined(separator: "\n"), forType: .string)
}

struct Linha: View {
    @ObservedObject var modelo: Modelo
    let item: Item
    let categoria: Categoria

    var body: some View {
        if item.revisar {
            revisao
        } else {
            selecionavel
        }
    }

    private var textos: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                Text(item.nome)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(textosBloqueados ? cinzaTexto : tinta)
                    .lineLimit(1).truncationMode(.middle)
                if item.irreversivel {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                        .help("Não dá para recuperar")
                }
            }
            if !item.detalhe.isEmpty {
                Text(item.detalhe).font(.footnote).foregroundStyle(cinzaTexto)
            }
            if !item.caminhos.isEmpty {
                Text(item.caminhos.map(exibirCaminho).joined(separator: " · "))
                    .font(.caption).foregroundStyle(cinzaTexto)
                    .lineLimit(1).truncationMode(.middle)
                    .help(item.caminhos.map(exibirCaminho).joined(separator: "\n"))
            }
            if !item.revisar, !abertos.isEmpty {
                Text("Feche \(abertos.joined(separator: ", ")) e atualize")
                    .font(.footnote).foregroundStyle(.orange)
            }
            if let erro = modelo.erros[item.id] {
                Text(erro).font(.footnote).foregroundStyle(.red)
            }
        }
    }

    private var abertos: [String] { appsAbertos(item.apps) }
    private var bloqueado: Bool { item.bytes == nil || !abertos.isEmpty }
    private var textosBloqueados: Bool { bloqueado }

    private var selecionavel: some View {
        let marcado = modelo.marcados.contains(item.id)
        return Button {
            if bloqueado { return }
            if marcado { modelo.marcados.remove(item.id) } else { modelo.marcados.insert(item.id) }
        } label: {
            HStack(spacing: 14) {
                Ladrilho(icone: item.icone.isEmpty ? categoria.icone : item.icone, cor: Color(hex: categoria.cor))
                    .opacity(bloqueado ? 0.4 : 1)
                textos
                Spacer(minLength: 12)
                Text(item.bytes.map { (item.parcial ? "até " : "") + formatar($0) } ?? "sem permissão")
                    .font(.subheadline.weight(.medium)).monospacedDigit().foregroundStyle(tinta)
                Image(systemName: marcado ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 20))
                    .foregroundStyle(marcado ? azul : circulo)
                    .opacity(bloqueado ? 0.3 : 1)
            }
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(marcado ? .isSelected : [])
        .contextMenu {
            if !item.irreversivel, !item.caminhos.isEmpty {
                Button("Revelar no Finder") { revelarNoFinder(item.caminhos) }
            }
            if !item.caminhos.isEmpty {
                Button("Copiar caminho") { copiarCaminhos(item.caminhos) }
            }
        }
    }

    private var revisao: some View {
        HStack(spacing: 14) {
            Ladrilho(icone: item.icone.isEmpty ? categoria.icone : item.icone, cor: Color(hex: categoria.cor))
            textos
            Spacer(minLength: 12)
            Text(item.bytes.map(formatar) ?? "sem permissão")
                .font(.subheadline.weight(.medium)).monospacedDigit().foregroundStyle(tinta)
            Button("Revelar") { revelarNoFinder(item.caminhos) }
                .buttonStyle(.plain)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(azul)
                .padding(.horizontal, 10).padding(.vertical, 5)
                .background(trilho, in: Capsule())
                .help("Abrir no Finder para revisar manualmente")
        }
        .padding(.vertical, 12)
        .contextMenu {
            Button("Revelar no Finder") { revelarNoFinder(item.caminhos) }
            Button("Copiar caminho") { copiarCaminhos(item.caminhos) }
        }
    }
}

struct Grupo: View {
    @ObservedObject var modelo: Modelo
    let categoria: Categoria
    let itens: [Item]
    @Binding var recolhidas: Set<String>

    var body: some View {
        // "Marcar tudo" nunca inclui dados que não voltam, revisão manual ou bloqueados
        let seguros = itens.filter {
            !$0.revisar && !$0.irreversivel && $0.bytes != nil && appsAbertos($0.apps).isEmpty
        }.map(\.id)
        let todos = !seguros.isEmpty && seguros.allSatisfy(modelo.marcados.contains)
        let fechado = recolhidas.contains(categoria.nome)
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Button {
                    if fechado { recolhidas.remove(categoria.nome) } else { recolhidas.insert(categoria.nome) }
                } label: {
                    Image(systemName: fechado ? "chevron.right" : "chevron.down")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(cinzaTexto)
                        .frame(width: 14)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(fechado ? "Expandir \(categoria.nome)" : "Recolher \(categoria.nome)")

                Text(categoria.nome).font(.title3.weight(.bold)).foregroundStyle(tinta)
                Text(formatar(itens.reduce(0) { $0 + ($1.bytes ?? 0) }))
                    .font(.footnote).foregroundStyle(cinzaTexto)
                Spacer()
                if !seguros.isEmpty, !fechado {
                    Button(todos ? "Desmarcar" : "Marcar tudo") {
                        if todos { modelo.marcados.subtract(seguros) } else { modelo.marcados.formUnion(seguros) }
                    }
                    .buttonStyle(.plain).font(.footnote.weight(.semibold)).foregroundStyle(azul)
                }
            }
            .padding(.bottom, 4)
            if !fechado {
                ForEach(Array(itens.enumerated()), id: \.element.id) { entrada in
                    if entrada.offset > 0 {
                        Line().stroke(cinzaBorda, style: StrokeStyle(lineWidth: 1, dash: [4, 4])).frame(height: 1)
                    }
                    Linha(modelo: modelo, item: entrada.element, categoria: categoria)
                }
            }
        }
    }
}

struct Line: Shape {
    func path(in rect: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: rect.minX, y: rect.midY))
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        }
    }
}

struct AjudaView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Ajuda").font(.headline)
            Text("• Itens com ⚠ não podem ser recuperados depois de apagados.")
            Text("• “Marcar tudo” seleciona apenas itens seguros, sem apps abertos e sem dados irreversíveis.")
            Text("• “Revisar manualmente” não é apagado pelo FaxinaMac; use Revelar para abrir no Finder.")
            Text("• Pastas protegidas exigem Acesso Total ao Disco em Ajustes do Sistema.")
            Text("Atalhos: ⌘R atualizar • ⌘↩ abrir confirmação").foregroundStyle(cinzaTexto)
        }
        .font(.footnote)
        .padding(16)
        .frame(width: 360, alignment: .leading)
    }
}

struct BannerPermissao: View {
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "lock.shield.fill").foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 4) {
                Text("Alguns itens precisam de Acesso Total ao Disco")
                    .font(.footnote.weight(.semibold))
                Text("Sem essa permissão o FaxinaMac não consegue medir nem limpar essas pastas.")
                    .font(.caption).foregroundStyle(cinzaTexto)
                Button("Abrir Ajustes do Sistema") { abrirAjustesDisco() }
                    .buttonStyle(.plain)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(azul)
            }
            Spacer()
        }
        .padding(12)
        .background(cinzaFundo, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(cinzaBorda))
    }
}

struct ResumoLimpezaView: View {
    let resumo: ResumoLimpeza
    let fechar: () -> Void

    private var titulo: String {
        var partes: [String] = [resumo.cancelada ? "Limpeza cancelada" : "Limpeza concluída"]
        if resumo.liberado > 0 { partes.append("~\(formatar(resumo.liberado)) liberados") }
        if resumo.falhas > 0 { partes.append("\(resumo.falhas) falha(s)") }
        if resumo.removidos.isEmpty && resumo.falhas == 0 && !resumo.cancelada {
            partes.append("nada removido")
        }
        return partes.joined(separator: " • ")
    }

    private var corIcone: Color {
        if resumo.cancelada { return .orange }
        if resumo.falhas > 0 { return .orange }
        return .green
    }

    private var icone: String {
        if resumo.cancelada { return "xmark.circle.fill" }
        if resumo.falhas > 0 { return "exclamationmark.triangle.fill" }
        return "checkmark.circle.fill"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: icone).foregroundStyle(corIcone)
                Text(titulo).font(.subheadline.weight(.semibold))
                Spacer()
                Button { fechar() } label: {
                    Image(systemName: "xmark").font(.caption.weight(.bold)).foregroundStyle(cinzaTexto)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Fechar resumo")
            }
            if !resumo.removidos.isEmpty {
                Text("Removidos: \(resumo.removidos.joined(separator: ", "))")
                    .font(.caption).foregroundStyle(cinzaTexto)
                    .lineLimit(3)
            }
        }
        .padding(12)
        .background(cinzaFundo, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(cinzaBorda))
    }
}

enum OrdemItens: String, CaseIterable, Identifiable {
    case tamanho = "Tamanho"
    case nome = "Nome"
    var id: Self { self }
}

struct Controles: View {
    @Binding var busca: String
    @Binding var soSelecionaveis: Bool
    @Binding var ordem: OrdemItens

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").foregroundStyle(cinzaTexto)
                TextField("Buscar", text: $busca)
                    .textFieldStyle(.plain)
                    .accessibilityLabel("Buscar itens")
                if !busca.isEmpty {
                    Button { busca = "" } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(cinzaTexto)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Limpar busca")
                }
            }
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(cinzaFundo, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(cinzaBorda))

            Toggle("Só selecionáveis", isOn: $soSelecionaveis)
                .toggleStyle(.checkbox)
                .font(.footnote)
                .fixedSize()

            Picker("Ordenar", selection: $ordem) {
                ForEach(OrdemItens.allCases) { Text($0.rawValue).tag($0) }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .frame(width: 100)
            .help("Ordenar itens")
        }
    }
}

struct Resumo: View {
    @ObservedObject var modelo: Modelo
    @State private var mostrandoAjuda = false

    var body: some View {
        let liberavel = modelo.itens.filter { !$0.revisar }.reduce(0) { $0 + ($1.bytes ?? 0) }
        let uso: Double? = modelo.disco > 0
            ? min(max(Double(modelo.disco - modelo.livre) / Double(modelo.disco), 0), 1)
            : nil
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 14) {
                Ladrilho(icone: "internaldrive.fill", cor: azul)
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(formatar(modelo.livre)) livres").font(.title3.weight(.bold)).foregroundStyle(tinta)
                    Text("Dá para liberar até \(Text(formatar(liberavel)).foregroundColor(tinta))")
                        .font(.subheadline).foregroundStyle(cinzaTexto)
                }
                Spacer()
                Button { mostrandoAjuda = true } label: {
                    Image(systemName: "questionmark.circle.fill").font(.system(size: 18))
                        .foregroundStyle(cinzaTexto)
                }
                .buttonStyle(.plain)
                .help("Ajuda")
                .accessibilityLabel("Ajuda")
                .popover(isPresented: $mostrandoAjuda, arrowEdge: .bottom) { AjudaView() }

                Button { Task { await modelo.atualizar() } } label: {
                    Image(systemName: "arrow.clockwise").font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.white).frame(width: 26, height: 26).background(Color(hex: 0x8A94A6), in: Circle())
                }
                .buttonStyle(.plain)
                .help("Atualizar (⌘R)")
                .accessibilityLabel("Atualizar")
                .keyboardShortcut("r", modifiers: .command)
                .disabled(modelo.medindo || modelo.limpando)
                .opacity(modelo.medindo || modelo.limpando ? 0.4 : 1)
            }
            if let texto = modelo.ocupado {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text(texto).font(.footnote).foregroundStyle(cinzaTexto)
                }
            }
            Text("Uso do disco").font(.footnote).foregroundStyle(cinzaTexto)
            if let uso {
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(trilho)
                        Capsule().fill(azul).frame(width: g.size.width * uso)
                    }
                }
                .frame(height: 12)
                HStack {
                    Text("\(formatar(modelo.disco - modelo.livre)) usados")
                    Spacer()
                    Text("Total \(formatar(modelo.disco))")
                }
                .font(.footnote).foregroundStyle(cinzaTexto)
            } else {
                Text("Uso do disco indisponível")
                    .font(.footnote).foregroundStyle(cinzaTexto)
            }
        }
        .padding(18)
        .background(cinzaFundo, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(cinzaBorda))
    }
}

struct Pilula: ButtonStyle {
    let cor: Color
    var texto = Color.white
    @Environment(\.isEnabled) private var ativo

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.footnote.weight(.semibold))
            .foregroundStyle(texto)
            .padding(.horizontal, 20).padding(.vertical, 9)
            .background(cor, in: Capsule())
            .opacity(!ativo ? 0.4 : configuration.isPressed ? 0.8 : 1)
    }
}

struct Janela: View {
    @StateObject private var modelo = Modelo()
    @State private var confirmando = false
    @State private var cienteIrreversivel = false
    @State private var busca = ""
    @State private var soSelecionaveis = false
    @State private var ordem: OrdemItens = .tamanho
    @State private var recolhidas: Set<String> = []

    private func itensFiltrados(_ categoria: Categoria) -> [Item] {
        let termo = busca.trimmingCharacters(in: .whitespacesAndNewlines)
        var lista = modelo.itens.filter { $0.grupo == categoria.nome }
        if !termo.isEmpty {
            lista = lista.filter { item in
                item.nome.localizedCaseInsensitiveContains(termo)
                    || item.detalhe.localizedCaseInsensitiveContains(termo)
                    || item.caminhos.contains { exibirCaminho($0).localizedCaseInsensitiveContains(termo) }
            }
        }
        if soSelecionaveis {
            lista = lista.filter {
                !$0.revisar && !$0.irreversivel && $0.bytes != nil && appsAbertos($0.apps).isEmpty
            }
        }
        switch ordem {
        case .tamanho:
            lista.sort { ($0.bytes ?? 0) > ($1.bytes ?? 0) }
        case .nome:
            lista.sort { $0.nome.localizedStandardCompare($1.nome) == .orderedAscending }
        }
        return lista
    }

    var body: some View {
        let temVisiveis = categorias.contains { !itensFiltrados($0).isEmpty }
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Resumo(modelo: modelo)
                    if let resumo = modelo.resumoLimpeza {
                        ResumoLimpezaView(resumo: resumo) { modelo.resumoLimpeza = nil }
                    }
                    if modelo.temSemPermissao {
                        BannerPermissao()
                    }
                    ForEach(modelo.avisos, id: \.self) {
                        Text($0).font(.footnote).foregroundStyle(.orange)
                    }
                    // erros de itens que sumiram da lista depois de atualizar
                    ForEach(modelo.erros.filter { e in !modelo.itens.contains { $0.id == e.key } }.sorted { $0.key < $1.key }, id: \.key) {
                        Text("\($0.key): \($0.value)").font(.footnote).foregroundStyle(.red)
                    }
                    Controles(busca: $busca, soSelecionaveis: $soSelecionaveis, ordem: $ordem)
                    if !temVisiveis && !modelo.medindo {
                        Text("Nenhum item encontrado.")
                            .font(.footnote).foregroundStyle(cinzaTexto)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.vertical, 24)
                    }
                    ForEach(categorias, id: \.nome) { categoria in
                        let doGrupo = itensFiltrados(categoria)
                        if !doGrupo.isEmpty {
                            Grupo(modelo: modelo, categoria: categoria, itens: doGrupo, recolhidas: $recolhidas)
                        }
                    }
                    .disabled(modelo.medindo || modelo.limpando)
                }
                .padding(20)
            }
            Rectangle().fill(cinzaBorda).frame(height: 1)
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Marcado").font(.caption).foregroundStyle(cinzaTexto)
                    Text(formatar(modelo.total)).font(.title3.weight(.bold)).foregroundStyle(tinta)
                }
                Spacer()
                if modelo.limpando {
                    Button(modelo.cancelamentoSolicitado ? "Cancelando…" : "Cancelar limpeza") {
                        modelo.cancelarLimpeza()
                    }
                    .buttonStyle(Pilula(cor: trilho, texto: tinta))
                    .disabled(modelo.cancelamentoSolicitado)
                } else {
                    Button("Limpar…") {
                        cienteIrreversivel = false
                        confirmando = true
                    }
                    .buttonStyle(Pilula(cor: azul))
                    .disabled(modelo.marcados.isEmpty || modelo.medindo)
                    .keyboardShortcut(.return, modifiers: .command)
                }
            }
            .padding(.horizontal, 20).padding(.vertical, 14)
        }
        .background(fundo)
        .frame(minWidth: 520, idealWidth: 560, minHeight: 600, idealHeight: 760)
        .task { await modelo.atualizar() }
        .sheet(isPresented: $confirmando) {
            let temIrreversivel = modelo.selecionados.contains { $0.irreversivel }
            VStack(alignment: .leading, spacing: 14) {
                Text("Apagar de vez \(formatar(modelo.total))?").font(.title3.weight(.bold))
                ScrollView {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(modelo.selecionados) { item in
                            Text("\(item.irreversivel ? "⚠️ NÃO VOLTA: " : "")\(item.nome) — \(formatar(item.bytes ?? 0))")
                                .font(.footnote)
                                .foregroundStyle(item.irreversivel ? Color.red : tinta)
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }.frame(maxHeight: 260)
                if temIrreversivel {
                    Toggle("Entendi que itens marcados com ⚠️ não podem ser recuperados", isOn: $cienteIrreversivel)
                        .toggleStyle(.checkbox)
                        .font(.footnote)
                        .foregroundStyle(.red)
                }
                HStack {
                    Spacer()
                    Button("Cancelar") {
                        confirmando = false
                    }
                    .buttonStyle(Pilula(cor: trilho, texto: tinta))
                    .keyboardShortcut(.cancelAction)
                    Button("Apagar", role: .destructive) {
                        confirmando = false
                        Task { await modelo.limpar() }
                    }
                    .buttonStyle(Pilula(cor: Color(hex: 0xE5484D)))
                    .disabled(temIrreversivel && !cienteIrreversivel)
                }
            }
            .padding(22)
            .frame(width: 460)
            .background(fundo)
        }
    }
}

final class Delegado: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

struct FaxinaApp: App {
    @NSApplicationDelegateAdaptor(Delegado.self) private var delegado
    var body: some Scene {
        Window("FaxinaMac", id: "principal") { Janela() }
            .defaultSize(width: 560, height: 760)
    }
}

@main
enum Entrada {
    static func main() {
        let args = CommandLine.arguments
        if args.contains("--scan") {
            let r = varrer()
            for i in r.itens { print("\(i.id)\t\(i.bytes.map(formatar) ?? "sem permissão")\t\(i.nome)") }
            r.avisos.forEach { print($0) }
        } else if args.contains("--clean-test") {
            // nunca cai na janela: se as condições do teste falharem, sai com erro
            guard args.count == 3, args[1] == "--clean-test", ProcessInfo.processInfo.environment["FAXINA_TEST"] == "1",
                  home.hasPrefix("/tmp/") || home.hasPrefix("/private/tmp/") else {
                print("--clean-test exige FAXINA_TEST=1 e HOME em /tmp"); exit(2)
            }
            // só para teste com HOME falsa; comandos externos e Docker ficam de fora
            guard let item = medidores().lazy.compactMap({ $0() }).first(where: { $0.id == args[2] }) else {
                print("item não encontrado"); exit(1)
            }
            do { try executar(item); print("ok") } catch { print(error.localizedDescription); exit(1) }
        } else {
            FaxinaApp.main()
        }
    }
}
