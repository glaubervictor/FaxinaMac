import SwiftUI
import AppKit

struct Janela: View {
    @StateObject private var modelo = Modelo()
    @StateObject private var projetos = ModeloProjetos()
    @State private var secao: Secao = .visaoGeral

    var body: some View {
        HStack(spacing: 0) {
            BarraLateral(secao: $secao, modelo: modelo, projetos: projetos)
            Rectangle()
                .fill(Tema.borda.opacity(0.5))
                .frame(width: 1)
            VStack(spacing: 0) {
                CabecalhoPrincipal(titulo: secao.rawValue, secao: secao, modelo: modelo, projetos: projetos)
                Group {
                    switch secao {
                    case .visaoGeral:
                        VisaoGeralView(modelo: modelo, secao: $secao)
                    case .limpeza:
                        LimpezaView(modelo: modelo)
                    case .projetos:
                        ProjetosView(modelo: projetos)
                    case .revisao:
                        RevisaoView(modelo: modelo)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(Tema.fundo)
        .preferredColorScheme(.dark)
        .frame(minWidth: 960, idealWidth: 1080, minHeight: 660, idealHeight: 740)
        .task { await modelo.atualizar() }
    }
}

final class Delegado: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

struct FaxinaApp: App {
    @NSApplicationDelegateAdaptor(Delegado.self) private var delegado

    var body: some Scene {
        Window("FaxinaMac", id: "principal") { Janela() }
            .windowStyle(.hiddenTitleBar)
            .defaultSize(width: 1080, height: 740)
    }
}

@main
enum Entrada {
    static func main() {
        registrarFontes()
        let args = CommandLine.arguments
        if args.contains("--scan") {
            let r = varrer()
            for i in r.itens { print("\(i.id)\t\(i.bytes.map(formatar) ?? "sem permissão")\t\(i.nome)") }
            r.avisos.forEach { print($0) }
        } else if let indice = args.firstIndex(of: "--scan-projects") {
            guard args.count > indice + 1 else {
                print("uso: FaxinaMac --scan-projects <pasta>"); exit(2)
            }
            let r = varrerProjetos(raiz: args[indice + 1])
            for i in r.itens {
                print("\(i.projeto)\t\(i.nome)\t\(i.tipo)\t\(i.bytes.map(formatar) ?? "sem acesso")\t\(i.seguro ? "seguro" : "revisar")\t\(i.caminho)")
            }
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
