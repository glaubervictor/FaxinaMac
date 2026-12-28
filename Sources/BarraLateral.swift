import SwiftUI
import AppKit

enum Secao: String, CaseIterable, Identifiable {
    case visaoGeral = "Visão geral"
    case limpeza = "Limpeza"
    case projetos = "Projetos"
    case revisao = "Revisar manualmente"

    var id: String { rawValue }

    var icone: String {
        switch self {
        case .visaoGeral: return "gauge.with.dots.needle.67percent"
        case .limpeza: return "paintbrush.fill"
        case .projetos: return "folder.fill"
        case .revisao: return "eye.fill"
        }
    }

    var cor: Color {
        switch self {
        case .visaoGeral: return Tema.azulClaro
        case .limpeza: return Tema.laranja
        case .projetos: return Tema.roxo
        case .revisao: return Tema.ciano
        }
    }
}

struct BotaoIcone: ButtonStyle {
    @Environment(\.isEnabled) private var ativo
    var tamanho: CGFloat = 28

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(ativo ? Tema.textoSecundario : Tema.textoTerciario)
            .frame(width: tamanho, height: tamanho)
            .background(configuration.isPressed ? Tema.cartaoHover : Color.clear, in: Circle())
            .contentShape(Circle())
    }
}

struct BarraLateral: View {
    @Binding var secao: Secao
    @ObservedObject var modelo: Modelo
    @ObservedObject var projetos: ModeloProjetos
    @State private var avancadoAberto = false
    @State private var mostrandoAjuda = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Text("FaxinaMac")
                    .font(.faxina(15, peso: .bold, relativo: .headline))
                    .foregroundStyle(Tema.texto)
                Spacer()
                Button {
                    mostrandoAjuda = true
                } label: {
                    Image(systemName: "questionmark.circle")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Tema.textoSecundario)
                        .frame(width: 26, height: 26)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .help("Ajuda e atalhos")
                .accessibilityLabel("Ajuda e atalhos")
            }
            .padding(.horizontal, 16)
            .padding(.top, 38)
            .padding(.bottom, 20)

            VStack(spacing: 4) {
                ForEach(Secao.allCases) { item in
                    itemSidebar(item)
                }
            }
            .padding(.horizontal, 10)

            Spacer(minLength: 20)

            VStack(alignment: .leading, spacing: 4) {
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) { avancadoAberto.toggle() }
                } label: {
                    HStack(spacing: 10) {
                        Text("Avançado")
                            .font(.faxinaCorpoMedio)
                            .foregroundStyle(Tema.textoSecundario)
                        Spacer()
                        Image(systemName: avancadoAberto ? "chevron.up" : "chevron.down")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(Tema.textoSecundario)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(avancadoAberto ? "Recolher avançado" : "Expandir avançado")

                if avancadoAberto {
                    Button {
                        abrirAjustesDisco()
                    } label: {
                        itemAvancado(icone: "lock.shield", titulo: "Acesso Total ao Disco")
                    }
                    .buttonStyle(.plain)
                    .help("Abrir Ajustes do Sistema › Privacidade e Segurança › Acesso Total ao Disco")

                    Button {
                        mostrandoAjuda = true
                    } label: {
                        itemAvancado(icone: "questionmark.circle", titulo: "Ajuda e atalhos")
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .padding(.bottom, 16)
        }
        .frame(width: 242)
        .frame(maxHeight: .infinity)
        .background(Tema.barraLateral)
        .background(alignment: .top) {
            AreaArrastavel().frame(height: 34).frame(maxWidth: .infinity)
        }
        .sheet(isPresented: $mostrandoAjuda) {
            AjudaView { mostrandoAjuda = false }
                .preferredColorScheme(.dark)
        }
    }

    private func itemSidebar(_ item: Secao) -> some View {
        let ativo = secao == item
        return Button {
            secao = item
        } label: {
            HStack(spacing: 10) {
                Image(systemName: item.icone)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(ativo ? item.cor : item.cor.opacity(0.75))
                    .frame(width: 18)
                Text(item.rawValue)
                    .font(.faxinaCorpoMedio)
                    .foregroundStyle(ativo ? Tema.texto : Tema.textoSecundario)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                Spacer(minLength: 2)
                if item == .limpeza, !modelo.marcados.isEmpty {
                    Text("\(modelo.marcados.count)")
                        .font(.faxinaLegendaMedio)
                        .foregroundStyle(ativo ? Tema.texto : Tema.textoSecundario)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1)
                        .background(Tema.cartaoHover, in: Capsule())
                }
                if item == .projetos, !projetos.itens.isEmpty {
                    Text("\(projetos.itens.count)")
                        .font(.faxinaLegendaMedio)
                        .foregroundStyle(ativo ? Tema.texto : Tema.textoSecundario)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1)
                        .background(Tema.cartaoHover, in: Capsule())
                }
                if item == .revisao, !modelo.revisaoItens.isEmpty {
                    Text("\(modelo.revisaoItens.count)")
                        .font(.faxinaLegendaMedio)
                        .foregroundStyle(ativo ? Tema.texto : Tema.textoSecundario)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1)
                        .background(Tema.cartaoHover, in: Capsule())
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 10)
            .background(ativo ? Tema.cartaoSelecionado : Color.clear,
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(ativo ? .isSelected : [])
    }

    private func itemAvancado(icone: String, titulo: String) -> some View {
        HStack(spacing: 11) {
            Image(systemName: icone)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Tema.textoSecundario)
                .frame(width: 20)
            Text(titulo)
                .font(.faxinaCorpo)
                .foregroundStyle(Tema.textoSecundario)
                .lineLimit(1)
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .contentShape(Rectangle())
    }
}

struct CabecalhoPrincipal: View {
    let titulo: String
    let secao: Secao
    @ObservedObject var modelo: Modelo
    @ObservedObject var projetos: ModeloProjetos

    private var emProjetos: Bool { secao == .projetos }
    private var ocupado: Bool {
        emProjetos ? (projetos.medindo || projetos.limpando) : (modelo.medindo || modelo.limpando)
    }
    private var textoOcupado: String? {
        emProjetos ? (projetos.medindo ? (projetos.ocupado ?? "Analisando projetos…") : nil)
                   : (modelo.medindo ? (modelo.ocupado ?? "Medindo…") : nil)
    }

    var body: some View {
        ZStack {
            Text(titulo)
                .font(.faxina(13.5, peso: .bold, relativo: .headline))
                .foregroundStyle(Tema.texto)
            HStack {
                if let textoOcupado {
                    HStack(spacing: 6) {
                        ProgressView().controlSize(.small)
                        Text(textoOcupado)
                            .font(.faxinaLegenda)
                            .foregroundStyle(Tema.textoSecundario)
                            .lineLimit(1)
                    }
                    .padding(.leading, 24)
                }
                Spacer()
                Button {
                    if emProjetos {
                        Task { await projetos.atualizar() }
                    } else {
                        Task { await modelo.atualizar() }
                    }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .buttonStyle(BotaoIcone())
                .help("Atualizar (⌘R)")
                .accessibilityLabel("Atualizar")
                .keyboardShortcut("r", modifiers: .command)
                .disabled(ocupado)
                .opacity(ocupado ? 0.4 : 1)
                .padding(.trailing, 18)
            }
        }
        .frame(height: 54)
        .frame(maxWidth: .infinity)
        .background(Tema.fundo)
        .background(AreaArrastavel())
        .overlay(alignment: .bottom) {
            Rectangle().fill(Tema.borda.opacity(0.35)).frame(height: 1)
        }
    }
}

struct AjudaView: View {
    let fechar: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                Ladrilho(icone: "questionmark.circle.fill", cor: Tema.azul, lado: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Ajuda e atalhos")
                        .font(.faxina(16, peso: .bold, relativo: .headline))
                        .foregroundStyle(Tema.texto)
                    Text("Como o FaxinaMac protege seus arquivos")
                        .font(.faxinaLegenda)
                        .foregroundStyle(Tema.textoSecundario)
                }
                Spacer()
            }

            VStack(alignment: .leading, spacing: 9) {
                dica("exclamationmark.triangle.fill", Tema.laranja,
                     "Itens com ⚠ não podem ser recuperados depois de apagados.")
                dica("checkmark.circle.fill", Tema.verde,
                     "“Marcar tudo” seleciona apenas itens seguros, sem apps abertos e sem dados irreversíveis.")
                dica("eye.fill", Tema.ciano,
                     "“Revisar manualmente” não é apagado pelo FaxinaMac; use Revelar para abrir no Finder.")
                dica("lock.shield.fill", Tema.laranja,
                     "Pastas protegidas exigem Acesso Total ao Disco em Ajustes do Sistema.")
                dica("hand.raised.fill", Tema.azulClaro,
                     "Nada é enviado para a internet. Tudo é medido e removido localmente.")
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Atalhos")
                    .font(.faxinaLegendaMedio)
                    .foregroundStyle(Tema.textoSecundario)
                    .textCase(.uppercase)
                HStack(spacing: 8) {
                    atalho("⌘R", "Atualizar")
                    atalho("⌘↩", "Confirmar limpeza")
                }
            }

            HStack {
                Spacer()
                Button("Fechar") { fechar() }
                    .buttonStyle(BotaoPrimario())
                    .keyboardShortcut(.cancelAction)
            }
        }
        .padding(22)
        .frame(width: 460, alignment: .leading)
        .background(Tema.fundo)
    }

    private func dica(_ icone: String, _ cor: Color, _ texto: String) -> some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: icone)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(cor)
                .frame(width: 18)
            Text(texto)
                .font(.faxinaCorpo)
                .foregroundStyle(Tema.texto)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func atalho(_ tecla: String, _ descricao: String) -> some View {
        HStack(spacing: 7) {
            Text(tecla)
                .font(.faxinaLegendaMedio)
                .foregroundStyle(Tema.texto)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(Tema.cartaoHover, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
            Text(descricao)
                .font(.faxinaLegenda)
                .foregroundStyle(Tema.textoSecundario)
        }
        .padding(.trailing, 4)
    }
}

struct BannerPermissao: View {
    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: "lock.shield.fill")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Tema.laranja)
            VStack(alignment: .leading, spacing: 2) {
                Text("Alguns itens precisam de Acesso Total ao Disco")
                    .font(.faxinaCorpoMedio)
                    .foregroundStyle(Tema.texto)
                Text("Sem essa permissão o FaxinaMac não consegue medir nem limpar essas pastas.")
                    .font(.faxinaLegenda)
                    .foregroundStyle(Tema.textoSecundario)
            }
            Spacer(minLength: 10)
            Button("Abrir Ajustes") { abrirAjustesDisco() }
                .buttonStyle(BotaoSecundario())
        }
        .padding(14)
        .cartao(12)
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
        if resumo.cancelada || resumo.falhas > 0 { return Tema.laranja }
        return Tema.verde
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
                Text(titulo)
                    .font(.faxinaCorpoMedio)
                    .foregroundStyle(Tema.texto)
                Spacer()
                Button { fechar() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(Tema.textoSecundario)
                        .frame(width: 22, height: 22)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Fechar resumo")
            }
            if !resumo.removidos.isEmpty {
                Text("Removidos: \(resumo.removidos.joined(separator: ", "))")
                    .font(.faxinaLegenda)
                    .foregroundStyle(Tema.textoSecundario)
                    .lineLimit(3)
            }
        }
        .padding(14)
        .cartao(12)
    }
}

struct ConfirmacaoView: View {
    @ObservedObject var modelo: Modelo
    @Binding var confirmando: Bool
    @Binding var cienteIrreversivel: Bool

    private var temIrreversivel: Bool {
        modelo.selecionados.contains { $0.irreversivel }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 5) {
                Text("Apagar de vez \(formatar(modelo.total))?")
                    .font(.faxina(18, peso: .bold, relativo: .title3))
                    .foregroundStyle(Tema.texto)
                Text("Os itens abaixo serão removidos permanentemente. Confira antes de continuar.")
                    .font(.faxinaLegenda)
                    .foregroundStyle(Tema.textoSecundario)
            }

            ScrollView {
                VStack(spacing: 0) {
                    ForEach(Array(modelo.selecionados.enumerated()), id: \.element.id) { indice, item in
                        if indice > 0 {
                            Rectangle().fill(Tema.borda.opacity(0.5)).frame(height: 1)
                        }
                        HStack(spacing: 10) {
                            if item.irreversivel {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(Tema.laranja)
                            }
                            VStack(alignment: .leading, spacing: 1) {
                                Text(item.nome)
                                    .font(.faxinaCorpo)
                                    .foregroundStyle(item.irreversivel ? Tema.laranja : Tema.texto)
                                    .lineLimit(1)
                                if item.irreversivel {
                                    Text("Não pode ser recuperado")
                                        .font(.faxinaLegenda)
                                        .foregroundStyle(Tema.textoSecundario)
                                }
                            }
                            Spacer()
                            Text(formatar(item.bytes ?? 0))
                                .font(.faxinaCorpoMedio)
                                .foregroundStyle(Tema.texto)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                    }
                }
            }
            .frame(maxHeight: 250)
            .cartao(10)

            if temIrreversivel {
                VStack(alignment: .leading, spacing: 6) {
                    Toggle("Entendi que itens marcados com ⚠ não podem ser recuperados", isOn: $cienteIrreversivel)
                        .toggleStyle(.checkbox)
                        .font(.faxinaCorpoMedio)
                        .foregroundStyle(Tema.laranja)
                    Text("Lixeira, simuladores, arquivos do Xcode antigos e volumes Docker não vão para a lixeira.")
                        .font(.faxinaLegenda)
                        .foregroundStyle(Tema.textoSecundario)
                }
                .padding(12)
                .background(Tema.laranja.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(Tema.laranja.opacity(0.35), lineWidth: 1)
                )
            }

            HStack(spacing: 10) {
                Spacer()
                Button("Cancelar") {
                    confirmando = false
                }
                .buttonStyle(BotaoSecundario())
                .keyboardShortcut(.cancelAction)

                Button("Apagar") {
                    confirmando = false
                    Task { await modelo.limpar() }
                }
                .buttonStyle(BotaoPrimario(cor: Tema.vermelho))
                .disabled(temIrreversivel && !cienteIrreversivel)
            }
        }
        .padding(22)
        .frame(width: 480)
        .background(Tema.fundo)
    }
}
