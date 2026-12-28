import Foundation
import Darwin

@main
struct Testes {
    static var falhas = 0

    static func checar(_ condicao: Bool, _ mensagem: String) {
        if condicao {
            print("ok: \(mensagem)")
        } else {
            print("FALHOU: \(mensagem)")
            falhas += 1
        }
    }

    static func main() {
        criarEstrutura()
        testarBytesDocker()
        testarDockerJSON()
        testarShellTimeoutECancelamento()
        testarTamanhoSemPermissao()
        testarApagarSymlinkECancelamento()
        testarCatalogo()
        testarSelecionavel()
        testarProjetos()
        if falhas > 0 {
            print("\(falhas) falha(s)")
            exit(1)
        }
        print("todos os testes passaram")
    }

    static func criarEstrutura() {
        let fm = FileManager.default
        try? fm.createDirectory(atPath: home, withIntermediateDirectories: true)
        for dir in [
            "Library/Application Support/JetBrains/Rider2024.3",
            "Library/Caches/JetBrains/Rider2024.3",
            "Library/Application Support/JetBrains/Rider2025.1",
            "Library/Caches/JetBrains/Rider2025.1",
            ".cache/uv",
            ".cache/outro",
            "Pictures/Photos Library.photoslibrary",
            "base/sub",
            "fora",
        ] {
            try? fm.createDirectory(atPath: home + "/" + dir, withIntermediateDirectories: true)
        }
        for arquivo in [
            "Library/Application Support/JetBrains/Rider2024.3/config.xml",
            "Library/Caches/JetBrains/Rider2024.3/cache.bin",
            "Library/Application Support/JetBrains/Rider2025.1/config.xml",
            "Library/Caches/JetBrains/Rider2025.1/cache.bin",
            ".cache/uv/pacote",
            ".cache/outro/arquivo",
            "Pictures/Photos Library.photoslibrary/foto",
            "base/sub/arquivo.txt",
            "fora/alvo.txt",
        ] {
            try? Data("conteudo".utf8).write(to: URL(fileURLWithPath: home + "/" + arquivo))
        }
    }

    static func testarBytesDocker() {
        checar(bytesDocker("0B") == 0, "bytesDocker 0B")
        checar(bytesDocker("230.7kB") == 230_700, "bytesDocker 230.7kB")
        checar(bytesDocker("12.5MB") == 12_500_000, "bytesDocker 12.5MB")
        checar(bytesDocker("1.5GB") == 1_500_000_000, "bytesDocker 1.5GB")
        checar(bytesDocker("1.5GB (virtual 2GB)") == 1_500_000_000, "bytesDocker com sufixo virtual")
    }

    static func testarDockerJSON() {
        let json = """
        {
          "Images": [
            {"Repository":"<none>","Tag":"<none>","Containers":"0","UniqueSize":"12.5MB"},
            {"Repository":"app","Tag":"latest","Containers":"1","UniqueSize":"50MB"}
          ],
          "Containers": [
            {"State":"exited","Size":"231kB","Names":"parado1"},
            {"State":"created","Size":"0B","Names":"parado2"},
            {"State":"running","Size":"0B","Names":"ativo"}
          ],
          "Volumes": [
            {"Name":"volume_a","Links":"0","Size":"1.5GB"}
          ],
          "BuildCache": [
            {"Size":"100MB","InUse":"false"}
          ]
        }
        """
        guard let df = try? JSONDecoder().decode(DockerDf.self, from: Data(json.utf8)) else {
            checar(false, "decodificar DockerDf fixture")
            return
        }
        checar(df.Images?.count == 2, "DockerDf Images")
        checar(df.Containers?.count == 3, "DockerDf Containers")
        checar(df.Volumes?.first?.Size == "1.5GB", "DockerDf Volumes")
        checar(df.BuildCache?.first?.InUse == "false", "DockerDf BuildCache")
        let parados = (df.Containers ?? []).filter {
            ["created", "exited", "dead"].contains(($0.State ?? "").lowercased())
        }
        checar(parados.count == 2, "DockerDf containers parados")
        let soltas = (df.Images ?? []).filter {
            $0.Repository == "<none>" && $0.Tag == "<none>" && $0.Containers == "0"
        }
        checar(soltas.count == 1, "DockerDf imagens sem tag")
    }

    static func testarShellTimeoutECancelamento() {
        let inicio = Date()
        let r = Shell.run(["/bin/sh", "-c", "sleep 5"], timeout: 0.3)
        let duracao = Date().timeIntervalSince(inicio)
        checar(r.tempoEsgotado, "Shell.run timeout sinalizado")
        checar(duracao < 3, "Shell.run timeout respeitou o prazo")

        let cancelamento = Cancelamento()
        DispatchQueue.global().asyncAfter(deadline: .now() + 0.2) { cancelamento.cancelar() }
        let inicio2 = Date()
        let r2 = Shell.run(["/bin/sh", "-c", "sleep 5"], timeout: 5, cancelamento: cancelamento)
        checar(r2.cancelado, "Shell.run cancelamento sinalizado")
        checar(Date().timeIntervalSince(inicio2) < 3, "Shell.run cancelamento respeitou o prazo")
    }

    static func testarTamanhoSemPermissao() {
        let fm = FileManager.default
        let pasta = home + "/sem-acesso"
        try? fm.createDirectory(atPath: pasta, withIntermediateDirectories: true)
        try? Data("x".utf8).write(to: URL(fileURLWithPath: pasta + "/arquivo"))
        chmod(pasta, 0)
        let bytes = tamanho([pasta])
        chmod(pasta, 0o755)
        checar(bytes == nil, "tamanho retorna nil quando não tem permissão")
    }

    static func testarApagarSymlinkECancelamento() {
        let fm = FileManager.default
        let link = home + "/base/link"
        try? fm.removeItem(atPath: link)
        try? fm.createSymbolicLink(atPath: link, withDestinationPath: home + "/fora/alvo.txt")

        var foraRecusado = false
        do { try validar("/etc/hosts") } catch { foraRecusado = true }
        checar(foraRecusado, "validar recusa caminho fora da home")

        do {
            try apagar([home + "/base"], aPropriaPasta: false)
        } catch {
            checar(false, "apagar base sem erro: \(error.localizedDescription)")
        }
        checar(fm.fileExists(atPath: home + "/base"), "apagar sem aPropria mantém a pasta")
        checar(fm.fileExists(atPath: home + "/fora/alvo.txt"), "apagar symlink não segue para o destino")
        checar((try? fm.contentsOfDirectory(atPath: home + "/base"))?.isEmpty == true, "apagar esvazia conteúdo")

        let cancelamento = Cancelamento()
        cancelamento.cancelar()
        var cancelou = false
        do {
            try apagar([home + "/base"], aPropriaPasta: false, cancelamento: cancelamento)
        } catch is OperacaoCancelada {
            cancelou = true
        } catch {}
        checar(cancelou, "apagar respeita cancelamento")
    }

    static func testarCatalogo() {
        let itens = medidores().compactMap { $0() }

        let atual = itens.first { $0.id == "rider-Rider2025.1" }
        checar(atual != nil, "Rider atual aparece no catálogo")
        checar(atual?.irreversivel == false, "Rider atual não é irreversível")
        checar(atual?.caminhos.count == 1 &&
               atual?.caminhos.first?.contains("Library/Caches/JetBrains/Rider2025.1") == true &&
               atual?.caminhos.first?.contains("Application Support") == false,
               "Rider atual só oferece caches")

        let antigo = itens.first { $0.id == "rider-Rider2024.3" }
        checar(antigo?.irreversivel == true, "Rider antigo continua irreversível")
        checar(antigo?.caminhos.contains { $0.contains("Application Support/JetBrains/Rider2024.3") } == true,
               "Rider antigo inclui configurações")

        checar(itens.contains { $0.id == "uv" }, "uv aparece como item específico")
        checar(!itens.contains { $0.id == "cache-uv" }, "uv não aparece duplicado em ~/.cache")
        checar(itens.contains { $0.id == "cache-outro" }, "outros caches continuam aparecendo")

        let fotos = itens.first { $0.id == "revisar-fotos" }
        checar(fotos?.revisar == true, "itens sensíveis são marcados como revisão manual")
        checar(fotos?.grupo == "Revisar manualmente", "categoria de revisão manual")
    }

    static func testarSelecionavel() {
        func item(bytes: Int64?, revisar: Bool = false, irreversivel: Bool = false,
                  apps: [String] = []) -> Item {
            Item(id: "teste", grupo: "Teste", nome: "Teste", apps: apps,
                 irreversivel: irreversivel, bytes: bytes, revisar: revisar,
                 limpar: { _ in })
        }

        checar(selecionavel(item(bytes: 10)), "item medido e livre é selecionável")
        checar(!selecionavel(item(bytes: nil)), "item sem permissão não é selecionável")
        checar(!selecionavel(item(bytes: 10, revisar: true)), "item de revisão não é selecionável")
        checar(selecionavel(item(bytes: 10, irreversivel: true, apps: ["AppInexistenteXYZ"])),
               "item irreversível continua selecionável individualmente")
        checar(selecionavel(item(bytes: 10, apps: ["AppInexistenteXYZ"])),
               "item sem app aberto é selecionável")
    }

    static func testarProjetos() {
        let fm = FileManager.default
        let raiz = home + "/projetos"
        func criarAbsoluto(_ caminho: String, dados: Int = 16) {
            let url = URL(fileURLWithPath: caminho)
            try? fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? Data(repeating: 1, count: dados).write(to: url)
        }
        func criar(_ rel: String, dados: Int = 16) {
            criarAbsoluto(raiz + "/" + rel, dados: dados)
        }
        func criarPasta(_ rel: String) {
            try? fm.createDirectory(atPath: raiz + "/" + rel, withIntermediateDirectories: true)
        }

        criar("nodeapp/package.json")
        criar("nodeapp/src/main.js")
        criar("nodeapp/node_modules/pkg/index.js", dados: 1024)
        criar("nodeapp/node_modules/pkg/node_modules/inner/dep.js", dados: 512)
        criar("nodeapp/.next/cache.bin")
        criar("nodeapp/dist/app.js")
        criar("rustapp/Cargo.toml")
        criar("rustapp/src/main.rs")
        criar("rustapp/target/debug/bin", dados: 2048)
        criar("rustapp/.git/config")
        criar("falso/target/lixo.bin")
        criar("dotnetapp/App.csproj")
        criar("dotnetapp/Program.cs")
        criar("dotnetapp/bin/Debug/app.dll")
        criar("dotnetapp/obj/project.assets.json")
        criar("pyapp/requirements.txt")
        criar("pyapp/main.py")
        criar("pyapp/__pycache__/x.pyc")
        criar("pyapp/.venv/lib/site.py")
        criar("javaapp/build.gradle.kts")
        criar("javaapp/src/Main.java")
        criar("javaapp/build/libs/app.jar")
        criar("javaapp/.gradle/cache.bin")
        criar("flutterapp/pubspec.yaml")
        criar("flutterapp/lib/main.dart")
        criar("flutterapp/build/app.apk")
        criar("flutterapp/.dart_tool/package_config.json")
        criar("swiftapp/Package.swift")
        criar("swiftapp/Sources/main.swift")
        criar("swiftapp/.build/debug/tool")
        criar("goapp/go.mod")
        criar("goapp/main.go")
        criarAbsoluto(home + "/Library/Caches/go-build/ab/cache", dados: 256)
        criarAbsoluto(home + "/go/pkg/mod/cache/download", dados: 256)

        let link = raiz + "/nodeapp/shadow"
        try? fm.removeItem(atPath: link)
        try? fm.createSymbolicLink(atPath: link, withDestinationPath: home + "/fora")

        let r = varrerProjetos(raiz: raiz)
        let itens = r.itens
        func achar(_ projeto: String, _ nome: String) -> ArtefatoProjeto? {
            itens.first { $0.projeto == projeto && $0.nome == nome }
        }

        let nodeModules = achar("nodeapp", "node_modules")
        checar(nodeModules?.seguro == true, "projetos: node_modules é seguro")
        checar(nodeModules?.raiz == raiz, "projetos: artefato guarda a raiz escolhida")
        checar(nodeModules?.bytes != nil && (nodeModules?.bytes ?? 0) > 1024,
               "projetos: node_modules tem tamanho medido")
        checar(!itens.contains { $0.caminho.contains("node_modules/pkg/node_modules") },
               "projetos: não desce dentro de node_modules")
        checar(achar("nodeapp", ".next")?.seguro == true, "projetos: .next é seguro")
        checar(achar("nodeapp", "dist")?.seguro == false, "projetos: dist fica para revisão")

        checar(achar("rustapp", "target")?.seguro == true, "projetos: target do Rust é seguro")
        checar(!itens.contains { $0.projeto == "falso" }, "projetos: target sem Cargo.toml não aparece")
        checar(achar("dotnetapp", "bin")?.seguro == true && achar("dotnetapp", "obj")?.seguro == true,
               "projetos: bin/obj do .NET são seguros")
        checar(!itens.contains { $0.caminho.contains(".git") }, "projetos: ignora .git")
        checar(achar("pyapp", "__pycache__")?.seguro == true, "projetos: __pycache__ é seguro")
        checar(achar("pyapp", ".venv")?.seguro == false, "projetos: .venv fica para revisão")
        checar(achar("javaapp", "build")?.seguro == true && achar("javaapp", ".gradle")?.seguro == true,
               "projetos: build/.gradle do Gradle são seguros")
        checar(achar("flutterapp", "build")?.seguro == true && achar("flutterapp", ".dart_tool")?.seguro == true,
               "projetos: build/.dart_tool do Flutter são seguros")
        checar(achar("swiftapp", ".build")?.seguro == true, "projetos: .build do SwiftPM é seguro")
        checar(achar("Go (cache global)", "Go build cache")?.seguro == true,
               "projetos: cache global go-build aparece com go.mod")
        checar(achar("Go (cache global)", "Go module cache")?.seguro == true,
               "projetos: cache global go/pkg/mod aparece com go.mod")
        checar(achar("Go (cache global)", "Go build cache")?.raiz == home,
               "projetos: cache global usa a home como raiz autorizada")
        checar(!itens.contains { $0.caminho.contains("/shadow") }, "projetos: não segue link simbólico")

        if let alvo = nodeModules {
            var recusouForaDaRaiz = false
            do { try validar(alvo.caminho, raiz: raiz + "/rustapp") } catch { recusouForaDaRaiz = true }
            checar(recusouForaDaRaiz, "projetos: validar recusa caminho fora da raiz escolhida")

            do {
                try apagar(alvo.caminhos, aPropriaPasta: alvo.aPropriaPasta, raiz: alvo.raiz)
                checar(!fm.fileExists(atPath: alvo.caminho), "projetos: apagar remove node_modules")
                checar(fm.fileExists(atPath: raiz + "/nodeapp/package.json"),
                       "projetos: apagar preserva package.json")
                checar(fm.fileExists(atPath: raiz + "/nodeapp/src/main.js"),
                       "projetos: apagar preserva fontes")
                checar(fm.fileExists(atPath: raiz + "/nodeapp/dist/app.js"),
                       "projetos: apagar preserva itens não marcados")
            } catch {
                checar(false, "projetos: apagar node_modules sem erro: \(error.localizedDescription)")
            }
        } else {
            checar(false, "projetos: node_modules encontrado")
        }

        // Pasta escolhida fora da home
        let externa = URL(fileURLWithPath: home + "/../projetos-externos")
            .resolvingSymlinksInPath().path
        try? fm.createDirectory(atPath: externa + "/site/node_modules", withIntermediateDirectories: true)
        try? Data("x".utf8).write(to: URL(fileURLWithPath: externa + "/site/package.json"))
        try? Data("y".utf8).write(to: URL(fileURLWithPath: externa + "/site/node_modules/a.js"))
        let rExterno = varrerProjetos(raiz: externa)
        let itemExterno = rExterno.itens.first { $0.projeto == "site" && $0.nome == "node_modules" }
        checar(itemExterno != nil, "projetos: varre pasta escolhida fora da home")
        if let itemExterno {
            var recusouHome = false
            do { try validar(itemExterno.caminho) } catch { recusouHome = true }
            checar(recusouHome, "projetos: raiz externa não vale para a limpeza normal")
            do {
                try apagar(itemExterno.caminhos, aPropriaPasta: true, raiz: itemExterno.raiz)
                checar(!fm.fileExists(atPath: itemExterno.caminho) &&
                       fm.fileExists(atPath: externa + "/site/package.json"),
                       "projetos: apaga na raiz externa preservando o projeto")
            } catch {
                checar(false, "projetos: apagar em raiz externa: \(error.localizedDescription)")
            }
        }

        let cancelado = Cancelamento()
        cancelado.cancelar()
        let rCancelado = varrerProjetos(raiz: raiz, cancelamento: cancelado)
        checar(rCancelado.cancelada && rCancelado.itens.isEmpty, "projetos: cancelamento interrompe varredura")

        try? fm.removeItem(atPath: home + "/Library/Caches/go-build")
        try? fm.removeItem(atPath: home + "/go")
        try? fm.removeItem(atPath: externa)
    }
}
