import SwiftUI
import AppKit
import CoreText

// MARK: - Fontes

enum PesoFaxina {
    case regular
    case medium
    case semibold
    case bold

    var nome: String {
        switch self {
        case .regular: return "Roboto-Regular"
        case .medium, .semibold: return "Roboto-Medium"
        case .bold: return "Roboto-Bold"
        }
    }
}

/// Registra as fontes embutidas em Resources/Fonts (além do ATSApplicationFontsPath do Info.plist).
func registrarFontes() {
    let fm = FileManager.default
    let pastas = [
        Bundle.main.resourceURL?.appendingPathComponent("Fonts"),
        Bundle.main.bundleURL.appendingPathComponent("Contents/Resources/Fonts"),
        URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("Resources/Fonts"),
    ].compactMap { $0 }

    for pasta in pastas where fm.fileExists(atPath: pasta.path) {
        let arquivos = (try? fm.contentsOfDirectory(at: pasta, includingPropertiesForKeys: nil)) ?? []
        for url in arquivos where ["ttf", "otf"].contains(url.pathExtension.lowercased()) {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
        return
    }
}

extension Font {
    static func faxina(_ tamanho: CGFloat, peso: PesoFaxina = .regular,
                       relativo: Font.TextStyle = .body) -> Font {
        .custom(peso.nome, size: tamanho, relativeTo: relativo)
    }

    static let faxinaTituloPagina = Font.faxina(17, peso: .bold, relativo: .headline)
    static let faxinaHero = Font.faxina(19, peso: .bold, relativo: .title3)
    static let faxinaTituloCartao = Font.faxina(14, peso: .medium, relativo: .headline)
    static let faxinaSecao = Font.faxina(15, peso: .bold, relativo: .headline)
    static let faxinaCorpo = Font.faxina(13, peso: .regular, relativo: .body)
    static let faxinaCorpoMedio = Font.faxina(13, peso: .medium, relativo: .body)
    static let faxinaBotao = Font.faxina(12.5, peso: .medium, relativo: .callout)
    static let faxinaLegenda = Font.faxina(11.5, peso: .regular, relativo: .caption)
    static let faxinaLegendaMedio = Font.faxina(11.5, peso: .medium, relativo: .caption)
    static let faxinaNumero = Font.faxina(19, peso: .bold, relativo: .title3)
    static let faxinaNumeroMedio = Font.faxina(13.5, peso: .medium, relativo: .subheadline)
}

// MARK: - Cores do tema escuro (baseado no visual aprovado)

extension Color {
    init(hex: UInt32) {
        self.init(red: Double(hex >> 16 & 0xFF) / 255,
                  green: Double(hex >> 8 & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}

enum Tema {
    static let fundo = Color(hex: 0x1B1D1F)
    static let barraLateral = Color(hex: 0x242629)
    static let cartao = Color(hex: 0x2B2D30)
    static let cartaoHover = Color(hex: 0x35383C)
    static let cartaoSelecionado = Color(hex: 0x3A3D42)
    static let borda = Color(hex: 0x3B3E43)
    static let trilho = Color(hex: 0x3B3F45)
    static let azul = Color(hex: 0x2389F7)
    static let azulClaro = Color(hex: 0x6FB6FF)
    static let verde = Color(hex: 0x3DDC84)
    static let laranja = Color(hex: 0xFFB020)
    static let vermelho = Color(hex: 0xFF5A5F)
    static let roxo = Color(hex: 0xB389F5)
    static let rosa = Color(hex: 0xE766C0)
    static let ciano = Color(hex: 0x35B8A6)
    static let texto = Color(hex: 0xF3F4F6)
    static let textoSecundario = Color(hex: 0x9AA1AA)
    static let textoTerciario = Color(hex: 0x757D87)
}

// MARK: - Janela arrastável (title bar oculta)

struct AreaArrastavel: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { Vista() }
    func updateNSView(_ nsView: NSView, context: Context) {}

    final class Vista: NSView {
        override var mouseDownCanMoveWindow: Bool { true }
    }
}

// MARK: - Componentes básicos

/// Botão principal azul (como "Verificar de novo" / "Revisar limpeza" do visual de referência).
struct BotaoPrimario: ButtonStyle {
    @Environment(\.isEnabled) private var ativo
    var cor: Color = Tema.azul

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.faxinaBotao)
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 9)
            .background(cor.opacity(ativo ? 1 : 0.45), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .opacity(configuration.isPressed ? 0.8 : 1)
            .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
    }
}

/// Botão secundário cinza (como "Ver atualizações" / "Revelar" do visual de referência).
struct BotaoSecundario: ButtonStyle {
    @Environment(\.isEnabled) private var ativo

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.faxinaBotao)
            .foregroundStyle(Tema.texto)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Tema.cartaoHover.opacity(ativo ? 1 : 0.5),
                        in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .opacity(configuration.isPressed ? 0.75 : 1)
            .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
    }
}

/// Botão de texto/ícone sem fundo.
struct BotaoDiscreto: ButtonStyle {
    @Environment(\.isEnabled) private var ativo

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.faxinaBotao)
            .foregroundStyle(ativo ? Tema.azulClaro : Tema.textoTerciario)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(configuration.isPressed ? Tema.cartaoHover : Color.clear,
                        in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            .opacity(ativo ? 1 : 0.6)
    }
}

/// Cartão padrão do tema.
struct CartaoFundo: ViewModifier {
    var raio: CGFloat = 14

    func body(content: Content) -> some View {
        content
            .background(Tema.cartao, in: RoundedRectangle(cornerRadius: raio, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: raio, style: .continuous)
                    .stroke(Tema.borda.opacity(0.55), lineWidth: 1)
            )
    }
}

extension View {
    func cartao(_ raio: CGFloat = 14) -> some View { modifier(CartaoFundo(raio: raio)) }

    /// Permite que o clique que ativa a janela já dispare o controle,
    /// em vez de exigir um segundo clique.
    @ViewBuilder
    func recebeCliqueNaAtivacao() -> some View {
        if #available(macOS 15.0, *) {
            allowsWindowActivationEvents(true)
        } else {
            self
        }
    }
}

struct Ladrilho: View {
    let icone: String
    let cor: Color
    var lado: CGFloat = 38

    var body: some View {
        RoundedRectangle(cornerRadius: lado * 0.27, style: .continuous)
            .fill(cor.opacity(0.2))
            .frame(width: lado, height: lado)
            .overlay(
                Image(systemName: icone)
                    .font(.system(size: lado * 0.44, weight: .semibold))
                    .foregroundStyle(cor)
            )
    }
}

struct BarraProgresso: View {
    let valor: Double
    let cor: Color

    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Tema.trilho)
                Capsule()
                    .fill(cor)
                    .frame(width: max(0, min(g.size.width, g.size.width * valor)))
            }
        }
        .frame(height: 6)
    }
}

struct TituloSecao: View {
    let texto: String

    var body: some View {
        Text(texto)
            .font(.faxinaSecao)
            .foregroundStyle(Tema.texto)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct EstadoVazio: View {
    let icone: String
    let titulo: String
    let detalhe: String

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: icone)
                .font(.system(size: 28, weight: .medium))
                .foregroundStyle(Tema.textoTerciario)
            Text(titulo).font(.faxinaCorpoMedio).foregroundStyle(Tema.texto)
            Text(detalhe)
                .font(.faxinaLegenda)
                .foregroundStyle(Tema.textoSecundario)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 340)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 36)
        .padding(.horizontal, 20)
        .cartao()
    }
}
