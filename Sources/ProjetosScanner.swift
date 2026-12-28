import Foundation

struct ArtefatoProjeto: Identifiable {
    let id: String
    let projeto: String
    let nome: String
    let tipo: String
    let detalhe: String
    let icone: String
    let caminho: String
    let caminhos: [String]
    let bytes: Int64?
    let seguro: Bool
    let aPropriaPasta: Bool
    let raiz: String
}

private struct ContextoProjeto {
    var node = false
    var cargo = false
    var dotnet = false
    var go = false
    var python = false
    var gradle = false
    var maven = false
    var flutter = false
    var swiftpm = false
}

private struct RegraArtefato {
    let tipo: String
    let detalhe: String
    let icone: String
    let seguro: Bool
}

private struct CandidatoProjeto {
    let id: String
    let projeto: String
    let nome: String
    let tipo: String
    let detalhe: String
    let icone: String
    let caminho: String
    let caminhos: [String]
    let seguro: Bool
    let aPropriaPasta: Bool
    let raiz: String
}

private func contextoDosMarcadores(_ nomes: Set<String>) -> (ContextoProjeto, Bool) {
    var c = ContextoProjeto()
    var achou = false

    if nomes.contains("package.json") { c.node = true; achou = true }
    if nomes.contains("Cargo.toml") { c.cargo = true; achou = true }
    if nomes.contains("go.mod") { c.go = true; achou = true }
    if nomes.contains(where: { $0.hasSuffix(".csproj") || $0.hasSuffix(".fsproj")
        || $0.hasSuffix(".vbproj") || $0.hasSuffix(".sln") }) {
        c.dotnet = true; achou = true
    }
    if nomes.contains("pyproject.toml") || nomes.contains("setup.py")
        || nomes.contains("requirements.txt") || nomes.contains("Pipfile") {
        c.python = true; achou = true
    }
    if nomes.contains("build.gradle") || nomes.contains("build.gradle.kts")
        || nomes.contains("settings.gradle") || nomes.contains("settings.gradle.kts") {
        c.gradle = true; achou = true
    }
    if nomes.contains("pom.xml") { c.maven = true; achou = true }
    if nomes.contains("pubspec.yaml") { c.flutter = true; achou = true }
    if nomes.contains("Package.swift") { c.swiftpm = true; achou = true }

    return (c, achou)
}

private func regraPara(nome: String, contexto: ContextoProjeto) -> RegraArtefato? {
    // Node
    if nome == "node_modules" {
        return RegraArtefato(tipo: "Node", detalhe: "Dependências instaladas; reinstale com npm/yarn/pnpm install",
                             icone: "shippingbox.fill", seguro: true)
    }
    if contexto.node {
        switch nome {
        case ".next", ".nuxt", ".turbo", ".parcel-cache", ".vite", ".svelte-kit", ".angular", ".expo":
            return RegraArtefato(tipo: "Node", detalhe: "Cache de build do Node; regenerado na próxima execução",
                                 icone: "shippingbox.fill", seguro: true)
        case "dist":
            return RegraArtefato(tipo: "Node", detalhe: "Saída de build/distribuição; confira antes de apagar",
                                 icone: "archivebox.fill", seguro: false)
        case "build", "out":
            return RegraArtefato(tipo: "Node", detalhe: "Saída de build; confira antes de apagar",
                                 icone: "archivebox.fill", seguro: false)
        default:
            break
        }
    }

    // Rust e Maven usam target/
    if nome == "target" {
        if contexto.cargo {
            return RegraArtefato(tipo: "Rust", detalhe: "Artefatos de compilação do Rust; cargo build recria",
                                 icone: "hammer.fill", seguro: true)
        }
        if contexto.maven {
            return RegraArtefato(tipo: "Java", detalhe: "Saída de build do Maven; mvn package recria",
                                 icone: "hammer.fill", seguro: true)
        }
        return nil
    }

    // .NET
    if contexto.dotnet {
        switch nome {
        case "bin", "obj", "TestResults":
            return RegraArtefato(tipo: ".NET", detalhe: "Saída/objetos intermediários do build .NET; dotnet build recria",
                                 icone: "square.stack.3d.up.fill", seguro: true)
        case ".vs":
            return RegraArtefato(tipo: ".NET", detalhe: "Cache do Visual Studio; regenerado",
                                 icone: "square.stack.3d.up.fill", seguro: true)
        default:
            break
        }
    }

    // Python
    if nome == "__pycache__" || nome == ".pytest_cache" || nome == ".mypy_cache"
        || nome == ".ruff_cache" || nome == ".tox" || nome == ".hypothesis" {
        return RegraArtefato(tipo: "Python", detalhe: "Cache de execução/ferramentas Python; regenerado",
                             icone: "terminal.fill", seguro: true)
    }
    if contexto.python && nome.hasSuffix(".egg-info") {
        return RegraArtefato(tipo: "Python", detalhe: "Metadados gerados pelo empacotamento Python",
                             icone: "terminal.fill", seguro: true)
    }
    if nome == ".venv" || (contexto.python && nome == "venv") {
        return RegraArtefato(tipo: "Python", detalhe: "Ambiente virtual; recrie com seus requisitos",
                             icone: "terminal.fill", seguro: false)
    }
    if contexto.python {
        switch nome {
        case "dist":
            return RegraArtefato(tipo: "Python", detalhe: "Saída de build/distribuição; confira antes de apagar",
                                 icone: "archivebox.fill", seguro: false)
        case "build":
            return RegraArtefato(tipo: "Python", detalhe: "Saída de build; confira antes de apagar",
                                 icone: "archivebox.fill", seguro: false)
        default:
            break
        }
    }

    // Java/Kotlin com Gradle
    if contexto.gradle {
        switch nome {
        case "build":
            return RegraArtefato(tipo: "Java", detalhe: "Saída de build do Gradle; regenerada no próximo build",
                                 icone: "hammer.fill", seguro: true)
        case ".gradle":
            return RegraArtefato(tipo: "Java", detalhe: "Cache local do Gradle; regenerado",
                                 icone: "hammer.fill", seguro: true)
        case "out":
            return RegraArtefato(tipo: "Java", detalhe: "Saída de build; confira antes de apagar",
                                 icone: "archivebox.fill", seguro: false)
        default:
            break
        }
    }
    if contexto.maven && (nome == "out" || nome == "build") {
        return RegraArtefato(tipo: "Java", detalhe: "Saída de build; confira antes de apagar",
                             icone: "archivebox.fill", seguro: false)
    }

    // Flutter/Dart
    if contexto.flutter {
        switch nome {
        case "build":
            return RegraArtefato(tipo: "Flutter", detalhe: "Saída de build do Flutter; regenerada no próximo build",
                                 icone: "square.grid.2x2.fill", seguro: true)
        case ".dart_tool":
            return RegraArtefato(tipo: "Flutter", detalhe: "Ferramentas e cache do Dart/Flutter; regenerado",
                                 icone: "square.grid.2x2.fill", seguro: true)
        default:
            break
        }
    }

    // Swift Package Manager
    if contexto.swiftpm && nome == ".build" {
        return RegraArtefato(tipo: "Swift", detalhe: "Build do Swift Package Manager; regenerado",
                             icone: "hammer.fill", seguro: true)
    }

    // Builds genéricos e cobertura
    if (contexto.node || contexto.python) && nome == "coverage" {
        return RegraArtefato(tipo: "Cobertura", detalhe: "Relatórios de cobertura; regenerados",
                             icone: "doc.text.fill", seguro: true)
    }
    if contexto.node && nome == "out" {
        return RegraArtefato(tipo: "Node", detalhe: "Saída de build; confira antes de apagar",
                             icone: "archivebox.fill", seguro: false)
    }

    // Cache genérico dentro de projetos
    if nome == ".cache" {
        return RegraArtefato(tipo: "Cache", detalhe: "Cache local do projeto; regenerado quando necessário",
                             icone: "archivebox.fill", seguro: true)
    }

    return nil
}

private func adicionarCachesGlobaisGo(exemplo: String, candidatos: inout [CandidatoProjeto]) {
    let fm = FileManager.default
    let buildPaths = [home + "/Library/Caches/go-build", home + "/.cache/go-build"]
        .filter { fm.fileExists(atPath: $0) }
    if !buildPaths.isEmpty {
        candidatos.append(CandidatoProjeto(
            id: "global-go-build", projeto: "Go (cache global)", nome: "Go build cache", tipo: "Go",
            detalhe: "Cache global de compilação do Go (visto em \(exemplo)); afeta todos os projetos",
            icone: "gearshape.fill", caminho: buildPaths[0], caminhos: buildPaths,
            seguro: true, aPropriaPasta: false, raiz: home))
    }
    let mod = home + "/go/pkg/mod"
    if fm.fileExists(atPath: mod) {
        candidatos.append(CandidatoProjeto(
            id: "global-go-mod", projeto: "Go (cache global)", nome: "Go module cache", tipo: "Go",
            detalhe: "Módulos baixados globalmente (visto em \(exemplo)); go mod download baixa de novo",
            icone: "shippingbox.fill", caminho: mod, caminhos: [mod],
            seguro: true, aPropriaPasta: false, raiz: home))
    }
}

func varrerProjetos(raiz escolhida: String,
                    progresso: (([ArtefatoProjeto]) -> Void)? = nil,
                    cancelamento: Cancelamento? = nil) -> (itens: [ArtefatoProjeto], avisos: [String], cancelada: Bool) {
    let fm = FileManager.default
    let raiz = caminhoCanonico(escolhida)
    var isDir: ObjCBool = false
    guard fm.fileExists(atPath: raiz, isDirectory: &isDir), isDir.boolValue else {
        return ([], ["Pasta de projetos não encontrada ou inacessível."], false)
    }
    guard raiz != "/" else {
        return ([], ["Escolha uma pasta de projetos válida."], false)
    }

    var avisos: [String] = []
    var candidatos: [CandidatoProjeto] = []
    var goExemplo: String? = nil
    var cancelada = false
    let raizNome = URL(fileURLWithPath: raiz).lastPathComponent

    func nomeDoProjeto(_ rel: String) -> String {
        rel.isEmpty ? raizNome : rel
    }

    func explorar(_ dir: String, _ rel: String, _ projetoAtual: String?, _ contextoAnterior: ContextoProjeto) {
        if cancelamento?.cancelado == true { cancelada = true; return }
        let urlDir = URL(fileURLWithPath: dir)
        let conteudo: [URL]
        do {
            conteudo = try fm.contentsOfDirectory(at: urlDir,
                                                  includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey],
                                                  options: [])
        } catch {
            if dir == raiz {
                avisos.append("Sem permissão para ler a pasta escolhida.")
            }
            return
        }

        var nomesArquivos = Set<String>()
        var subpastas: [URL] = []
        for url in conteudo {
            let valores = try? url.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
            if valores?.isSymbolicLink == true { continue }
            if valores?.isDirectory == true {
                subpastas.append(url)
            } else {
                nomesArquivos.insert(url.lastPathComponent)
            }
        }

        let (novoContexto, achouMarcador) = contextoDosMarcadores(nomesArquivos)
        let contexto = achouMarcador ? novoContexto : contextoAnterior
        let projeto = achouMarcador ? nomeDoProjeto(rel) : projetoAtual
        if contexto.go && goExemplo == nil {
            goExemplo = projeto ?? nomeDoProjeto(rel)
        }

        for sub in subpastas {
            if cancelamento?.cancelado == true { cancelada = true; return }
            let nome = sub.lastPathComponent
            if nome == ".git" || nome == ".hg" || nome == ".svn" { continue }
            if let regra = regraPara(nome: nome, contexto: contexto) {
                let caminho = sub.path
                let grupo = projeto ?? nomeDoProjeto(rel)
                candidatos.append(CandidatoProjeto(
                    id: caminho, projeto: grupo, nome: nome, tipo: regra.tipo,
                    detalhe: regra.detalhe, icone: regra.icone, caminho: caminho,
                    caminhos: [caminho], seguro: regra.seguro,
                    aPropriaPasta: true, raiz: raiz))
                continue
            }
            let relFilho = rel.isEmpty ? nome : rel + "/" + nome
            explorar(sub.path, relFilho, projeto, contexto)
            if cancelada { return }
        }
    }

    explorar(raiz, "", nil, ContextoProjeto())
    if cancelada { return ([], avisos, true) }

    if let exemplo = goExemplo {
        adicionarCachesGlobaisGo(exemplo: exemplo, candidatos: &candidatos)
    }

    var resultados = [ArtefatoProjeto?](repeating: nil, count: candidatos.count)
    let trava = NSLock()
    func instantaneo() -> [ArtefatoProjeto] {
        trava.lock()
        defer { trava.unlock() }
        return resultados.compactMap { $0 }
    }

    DispatchQueue.concurrentPerform(iterations: candidatos.count) { i in
        if cancelamento?.cancelado == true { return }
        let c = candidatos[i]
        let bytes = tamanho(c.caminhos, timeout: 120)
        if cancelamento?.cancelado == true { return }
        if let bytes, bytes == 0 { return }
        let artefato = ArtefatoProjeto(
            id: c.id, projeto: c.projeto, nome: c.nome, tipo: c.tipo, detalhe: c.detalhe,
            icone: c.icone, caminho: c.caminho, caminhos: c.caminhos, bytes: bytes,
            seguro: c.seguro, aPropriaPasta: c.aPropriaPasta, raiz: c.raiz)
        trava.lock()
        resultados[i] = artefato
        trava.unlock()
        progresso?(instantaneo())
    }

    if cancelamento?.cancelado == true { cancelada = true }

    let itens = instantaneo().sorted { a, b in
        let p = a.projeto.localizedCaseInsensitiveCompare(b.projeto)
        if p != .orderedSame { return p == .orderedAscending }
        let ba = a.bytes ?? 0
        let bb = b.bytes ?? 0
        if ba != bb { return ba > bb }
        return a.nome.localizedCaseInsensitiveCompare(b.nome) == .orderedAscending
    }
    return (itens, avisos, cancelada)
}
