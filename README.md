# FaxinaMac

**FaxinaMac** é um utilitário nativo para macOS que ajuda a liberar espaço em disco com segurança e transparência. Ele mede caches, logs, versões antigas de ferramentas de desenvolvimento, containers Docker e outros arquivos que costumam acumular com o tempo — mostrando o tamanho de cada item antes de você decidir o que apagar.

![Tela principal do FaxinaMac](docs/screenshot.png)

Foi feito pensando no dia a dia de quem desenvolve no macOS: em vez de um “limpar tudo” genérico, o FaxinaMac separa o que é seguro do que é irreversível, bloqueia itens em uso e deixa você escolher exatamente o que remover.

## Destaques

- **Nativo e leve:** SwiftUI/AppKit, sem dependências externas e sem servidor.
- **100% local:** nada é enviado para a internet e não há telemetria.
- **Seguro por padrão:** valida caminhos, não segue links simbólicos e confirma antes de apagar.
- **Medição progressiva:** os itens aparecem conforme são medidos, sem travar a interface.
- **Limpeza controlada:** progresso item a item, possibilidade de cancelar e resumo do que foi removido.
- **Foco em desenvolvimento:** Xcode, JetBrains/Rider, Gradle, Maven, npm, pnpm, NuGet, uv, pip, Go, Cargo, Bun, Homebrew e Docker.

## O que ele encontra

- **Navegadores:** caches de Dia e Google Chrome.
- **Apps:** caches de Spotify, Cursor e atualizações baixadas pelo ShipIt.
- **Desenvolvimento:** Xcode DerivedData/Archives/DeviceSupport, simuladores, Gradle, Maven, npm, pnpm, NuGet, uv, pip, Go, Cargo, Bun, Android AVD e JetBrains/Rider.
- **Sistema:** logs e Lixeira.
- **Docker:** build cache, imagens sem tag, containers parados, redes não usadas e volumes sem container.
- **Revisar manualmente:** backups de iPhone/iPad, Mail e Biblioteca de Fotos — aparecem com o tamanho, mas não são apagados pelo app; o botão **Revelar** abre o local no Finder.

## Segurança

O FaxinaMac foi desenhado para evitar acidentes:

- Itens irreversíveis (Lixeira, volumes Docker, versões antigas do Rider, simuladores etc.) têm aviso visual e exigem uma confirmação extra antes de apagar.
- Na versão atual do Rider, o app oferece apenas os caches; configurações e plugins são preservados.
- “Marcar tudo” nunca inclui itens irreversíveis, bloqueados por app aberto ou sem permissão de leitura.
- Antes de apagar, o app confere de novo se o aplicativo relacionado foi fechado.
- Caminhos fora da pasta do usuário ou que passem por links simbólicos são recusados.
- Comandos externos têm tempo limite e podem ser cancelados.
- Pastas protegidas pelo macOS mostram orientação para ativar o **Acesso Total ao Disco** nos Ajustes do Sistema.

## Requisitos

- macOS 14 ou superior.
- Xcode Command Line Tools (para compilar).

## Como usar

Baixe ou compile o `FaxinaMac.app` e abra normalmente. O app escaneia os locais conhecidos ao iniciar; use **Atualizar** (`⌘R`) para medir de novo.

Atalhos:

- `⌘R` — atualizar a medição.
- `⌘↩` — abrir a confirmação de limpeza.

Também é possível fazer um scan pela linha de comando:

```bash
./FaxinaMac.app/Contents/MacOS/FaxinaMac --scan
```

## Compilar

```bash
./build.sh
```

O script compila os arquivos Swift, gera o ícone e cria `FaxinaMac.app` na raiz do projeto.

Para instalar em Aplicativos:

```bash
rm -rf /Applications/FaxinaMac.app
ditto FaxinaMac.app /Applications/FaxinaMac.app
```

## Testes

```bash
./test.sh
```

Os testes usam uma pasta `HOME` temporária e cobrem, entre outras coisas: parsing de tamanhos do Docker, timeout/cancelamento de comandos, detecção de falta de permissão, remoção sem seguir links simbólicos, cancelamento de limpeza e a regra que preserva as configurações da versão atual do Rider.

## Estrutura do projeto

```text
Sources/
  App.swift      Interface SwiftUI, estado do app e resumo pós-limpeza
  Catalog.swift  Catálogo de locais, itens Docker e varredura paralela
  Engine.swift   Execução de comandos, validação de caminhos e remoção segura
Tests/
  Testes.swift   Testes automatizados
tools/
  gerar-icone.swift
build.sh         Gera o FaxinaMac.app
test.sh          Compila e roda os testes
```

## Aviso

O FaxinaMac apaga arquivos permanentemente. Itens irreversíveis não vão para a Lixeira. Revise sempre a confirmação antes de continuar — especialmente volumes Docker, simuladores, arquivos do Xcode e versões antigas de ferramentas.
