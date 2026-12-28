# FaxinaMac

**FaxinaMac** é um utilitário nativo para macOS que ajuda a liberar espaço em disco com segurança e transparência. Ele mede caches, logs, versões antigas de ferramentas de desenvolvimento, containers Docker, artefatos de projetos e outros arquivos que costumam acumular com o tempo — mostrando o tamanho de cada item antes de você decidir o que apagar.

Foi feito pensando no dia a dia de quem desenvolve no macOS: em vez de um “limpar tudo” genérico, o FaxinaMac separa o que é seguro do que é irreversível, bloqueia itens em uso e deixa você escolher exatamente o que remover.

## Baixar

Baixe o DMG mais recente na página de [Releases](https://github.com/glaubervictor/FaxinaMac/releases/latest). A release atual é a **v1.0.0**, com binário universal para Apple Silicon e Intel.

Como o app é assinado ad-hoc, o macOS pode pedir confirmação em **Ajustes do Sistema › Privacidade e Segurança** na primeira abertura.

## Telas

### Visão geral
![Visão geral do FaxinaMac](docs/screenshot.png)

A **Visão geral** resume o que dá para liberar, itens que merecem revisão manual, permissões de disco, estado do Docker e a privacidade — além dos cartões de **Disco**, **Liberável** e **Marcado** com barras de progresso.

### Limpeza
![Tela de Limpeza do FaxinaMac](docs/limpeza.png)

A **Limpeza** mostra o total marcado em destaque, busca por item, filtros “Todos” e “Só selecionáveis”, ordenação por tamanho ou nome, categorias recolhíveis e checkboxes por item. Itens irreversíveis aparecem com ⚠ e itens em uso ficam bloqueados (“Em uso”) até o app ser fechado.

### Projetos
![Tela de Projetos do FaxinaMac](docs/projetos.png)

Em **Projetos** você escolhe a pasta onde ficam seus projetos — inclusive fora da pasta do usuário. O FaxinaMac varre cada projeto e encontra `node_modules`, builds do .NET, Rust, Java, Flutter e SwiftPM, caches Python e caches globais do Go, agrupados por projeto. O botão **Marcar tudo** seleciona apenas artefatos seguros; `dist`, `build/out` ambíguo e `.venv` ficam para revisão manual.

### Revisão de exclusão de projetos
![Revisão antes de apagar artefatos de projetos](docs/projetos-revisao.png)

Antes de limpar projetos, o app abre uma tela de revisão com todos os artefatos que serão apagados permanentemente. É possível desmarcar itens, revelar cada pasta no Finder e conferir o total antes de confirmar.

### Revisar manualmente
![Tela de Revisar manualmente do FaxinaMac](docs/revisao.png)

Em **Revisar manualmente** ficam backups de iPhone/iPad, Mail e Biblioteca de Fotos. O FaxinaMac mostra o tamanho e o caminho, mas não apaga nada daqui: o botão **Revelar** abre o local no Finder para você decidir manualmente.

### Confirmação de limpeza
![Confirmação de limpeza do FaxinaMac](docs/confirmacao.png)

Antes de apagar, o app lista os itens selecionados e seus tamanhos. Quando há itens irreversíveis, é obrigatório marcar a caixa de ciência antes de liberar o botão **Apagar**.

### Ajuda e atalhos
![Ajuda e atalhos do FaxinaMac](docs/ajuda.png)

O botão de ajuda na barra lateral abre um resumo das regras de segurança e dos atalhos `⌘R` (atualizar) e `⌘↩` (abrir a confirmação de limpeza).

## Destaques

- **Nativo e leve:** SwiftUI/AppKit, sem dependências externas e sem servidor.
- **Universal:** DMG com binário para Apple Silicon e Intel.
- **Visual em tema escuro:** barra lateral com Visão geral, Limpeza, Projetos e Revisar manualmente, cartões e tipografia **Roboto** embutida no app (não precisa instalar a fonte).
- **100% local:** nada é enviado para a internet e não há telemetria.
- **Seguro por padrão:** valida raízes autorizadas, não segue links simbólicos e confirma antes de apagar.
- **Medição progressiva:** os itens aparecem conforme são medidos, sem travar a interface.
- **Limpeza controlada:** progresso item a item, possibilidade de cancelar e resumo do que foi removido.
- **Limpeza de projetos:** varre a pasta escolhida em busca de dependências, builds e caches regeneráveis, com revisão obrigatória antes da exclusão permanente.
- **Foco em desenvolvimento:** Xcode, JetBrains/Rider, Gradle, Maven, npm, pnpm, NuGet, uv, pip, Go, Cargo, Bun, Homebrew, Docker e projetos Node, .NET, Rust, Python, Java/Kotlin, Flutter/Dart e SwiftPM.

## O que ele encontra

- **Navegadores:** caches de Dia e Google Chrome.
- **Apps:** caches de Spotify, Cursor e atualizações baixadas pelo ShipIt.
- **Desenvolvimento:** Xcode DerivedData/Archives/DeviceSupport, simuladores, Gradle, Maven, npm, pnpm, NuGet, uv, pip, Go, Cargo, Bun, Android AVD e JetBrains/Rider.
- **Sistema:** logs e Lixeira.
- **Docker:** build cache, imagens sem tag, containers parados, redes não usadas e volumes sem container.
- **Projetos:** `node_modules` e caches Node, `bin`/`obj` do .NET, `target` do Rust, caches Python, builds Gradle/Maven, Flutter/Dart, SwiftPM e caches globais do Go.
- **Revisar manualmente:** backups de iPhone/iPad, Mail e Biblioteca de Fotos — aparecem com o tamanho, mas não são apagados pelo app; o botão **Revelar** abre o local no Finder.

## Segurança

O FaxinaMac foi desenhado para evitar acidentes:

- Itens irreversíveis (Lixeira, volumes Docker, versões antigas do Rider, simuladores etc.) têm aviso visual e exigem uma confirmação extra antes de apagar.
- Na versão atual do Rider, o app oferece apenas os caches; configurações e plugins são preservados.
- “Marcar tudo” nunca inclui itens irreversíveis, bloqueados por app aberto, sem permissão de leitura ou marcados para revisão manual.
- Antes de apagar, o app confere de novo se o aplicativo relacionado foi fechado.
- Caminhos fora da raiz autorizada (a pasta do usuário ou a pasta de projetos escolhida) ou que passem por links simbólicos são recusados.
- Em **Projetos**, a exclusão é permanente e sempre passa por uma tela de revisão; a varredura não entra em artefatos já encontrados nem segue links simbólicos.
- Comandos externos têm tempo limite e podem ser cancelados.
- Pastas protegidas pelo macOS mostram orientação para ativar o **Acesso Total ao Disco** nos Ajustes do Sistema.

## Requisitos

- macOS 14 ou superior.
- Apple Silicon ou Intel (o DMG das releases é universal).
- Xcode Command Line Tools (para compilar).

## Como usar

Baixe o DMG mais recente em [Releases](https://github.com/glaubervictor/FaxinaMac/releases/latest), abra o DMG e arraste o `FaxinaMac` para **Aplicativos** — ou compile com `./build.sh`. O app escaneia os locais conhecidos ao iniciar; use **Verificar de novo** ou `⌘R` para medir de novo.

A janela é organizada nas seguintes seções na barra lateral:

- **Visão geral:** resumo do que dá para liberar, pendências de permissão, estado do Docker e uso do disco.
- **Limpeza:** lista com busca, filtro “Só selecionáveis”, ordenação, categorias recolhíveis e o total marcado.
- **Projetos:** escolha uma pasta de projetos para encontrar dependências, builds e caches regeneráveis, com revisão antes de apagar.
- **Revisar manualmente:** backups, Mail e Fotos que o app apenas mostra com o botão **Revelar** — nada é apagado daqui.
- **Avançado:** acesso rápido aos Ajustes de **Acesso Total ao Disco** e à ajuda com atalhos.

Atalhos:

- `⌘R` — atualizar a medição (em qualquer tela).
- `⌘↩` — abrir a confirmação de limpeza (na tela Limpeza).

Também é possível fazer um scan pela linha de comando:

```bash
./FaxinaMac.app/Contents/MacOS/FaxinaMac --scan
./FaxinaMac.app/Contents/MacOS/FaxinaMac --scan-projects /caminho/dos/projetos
```

## Compilar

```bash
./build.sh
```

O script compila os arquivos Swift, gera o ícone, copia as fontes Roboto para o bundle e cria `FaxinaMac.app` na raiz do projeto.

Variáveis opcionais:

```bash
VERSION=1.2.3 BUILD_NUMBER=42 ARCHS="arm64 x86_64" ./build.sh
```

Com `ARCHS="arm64 x86_64"` é gerado um binário universal. Sem `ARCHS`, compila apenas para a arquitetura atual.

Para instalar em Aplicativos:

```bash
rm -rf /Applications/FaxinaMac.app
ditto FaxinaMac.app /Applications/FaxinaMac.app
```

## GitHub Actions (DMG)

O workflow `.github/workflows/dmg.yml` roda testes, gera o app universal (`arm64` + `x86_64`) e cria um DMG com atalho para `/Applications`:

- em push para `main`: publica o DMG como artifact do Actions;
- manualmente (`workflow_dispatch`): permite informar uma versão;
- em tag `v*`: além do artifact, cria uma GitHub Release com o DMG anexado.

Exemplo de release:

```bash
git tag v1.0.0
git push origin v1.0.0
```

O app é assinado ad-hoc. Sem certificado Developer ID e notarização da Apple, o macOS pode exibir aviso de segurança na primeira abertura.

## Testes

```bash
./test.sh
```

Os testes usam uma pasta `HOME` temporária e cobrem, entre outras coisas: parsing de tamanhos do Docker, timeout/cancelamento de comandos, detecção de falta de permissão, remoção sem seguir links simbólicos, cancelamento de limpeza, preservação das configurações da versão atual do Rider e detecção/remoção de artefatos de projetos Node, .NET, Rust, Python, Java, Flutter, SwiftPM e Go.

## Estrutura do projeto

```text
Sources/
  App.swift             Janela principal, entrada do app e modos CLI
  Estado.swift          Estado do app, limpeza progressiva/cancelável e helpers
  Theme.swift           Tema escuro, fontes Roboto e componentes visuais
  BarraLateral.swift    Navegação, cabeçalho, ajuda e diálogo de confirmação
  VisaoGeral.swift      Painel de visão geral e cartões de métricas
  Limpeza.swift         Lista de limpeza, filtros, ordenação e progresso
  ProjetosScanner.swift Varredura de projetos e regras de detecção por stack
  ProjetosModelo.swift  Estado, progresso e limpeza de projetos
  ProjetosView.swift    Tela de projetos, agrupamento, busca e filtros
  ProjetosRevisao.swift Revisão obrigatória antes da exclusão permanente
  Revisao.swift         Itens de revisão manual com Revelar no Finder
  Catalog.swift         Catálogo de locais, itens Docker e varredura paralela
  Engine.swift          Execução de comandos, validação de caminhos e remoção segura
Resources/
  Fonts/                Roboto Regular/Medium/Bold e licença Apache 2.0
Tests/
  Testes.swift          Testes automatizados
tools/
  gerar-icone.swift
docs/                   Prints das telas usados no README
.github/workflows/
  dmg.yml               Testes, build universal, DMG e release
build.sh                Gera o FaxinaMac.app com as fontes
test.sh                 Compila e roda os testes
```

## Créditos

A interface usa a fonte **Roboto**, do Google, licenciada sob Apache License 2.0 — veja `Resources/Fonts/Roboto-LICENSE.txt`. Os ícones são SF Symbols do macOS.

## Aviso

O FaxinaMac apaga arquivos permanentemente. Itens irreversíveis não vão para a Lixeira. Em **Projetos**, revise sempre a tela de confirmação antes de continuar — especialmente em pastas com builds, dependências ou caches que você ainda esteja usando.
