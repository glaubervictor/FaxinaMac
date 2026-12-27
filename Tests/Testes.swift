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
}
