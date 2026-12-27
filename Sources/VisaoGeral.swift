import SwiftUI

struct VisaoGeralView: View {
    @ObservedObject var modelo: Modelo
    @Binding var secao: Secao

    private var pontosAtencao: Int {
        var total = modelo.semPermissaoCount
        switch modelo.estadoDocker {
        case .parado, .erro: total += 1
        default: break
        }
        return total
    }

    private var tituloHero: String {
        if modelo.medindo && modelo.itens.isEmpty { return "Medindo seu Mac…" }
        return pontosAtencao > 0 ? "Está quase tudo certo" : "Tudo certo por aqui"
    }

    private var subtituloHero: String {
        if modelo.medindo && modelo.itens.isEmpty {
            return "Os itens aparecem conforme são analisados"
        }
        if pontosAtencao > 0 {
            return "\(pontosAtencao) \(pontosAtencao == 1 ? "ponto pede" : "pontos pedem") a sua atenção"
        }
        return "Nenhum ponto pendente na verificação"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                hero
                if let resumo = modelo.resumoLimpeza {
                    ResumoLimpezaView(resumo: resumo) { modelo.resumoLimpeza = nil }
                }
                listaAcoes
                metricas
            }
            .frame(maxWidth: 740)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 32)
            .padding(.top, 22)
            .padding(.bottom, 32)
        }
        .defaultScrollAnchor(.top)
    }

    private var hero: some View {
        HStack(spacing: 16) {
            Image(systemName: "heart.text.square.fill")
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(pontosAtencao > 0 ? Tema.laranja : Tema.verde)
            VStack(alignment: .leading, spacing: 4) {
                Text(tituloHero)
                    .font(.faxinaHero)
                    .foregroundStyle(Tema.texto)
                Text(subtituloHero)
                    .font(.faxinaCorpo)
                    .foregroundStyle(Tema.textoSecundario)
            }
            Spacer(minLength: 12)
            Button {
                Task { await modelo.atualizar() }
            } label: {
                HStack(spacing: 7) {
                    if modelo.medindo {
                        ProgressView().controlSize(.small)
                    }
                    Text(modelo.medindo ? "Verificando…" : "Verificar de novo")
                }
            }
            .buttonStyle(BotaoPrimario())
            .disabled(modelo.medindo || modelo.limpando)
        }
        .padding(20)
        .cartao(14)
    }

    private var listaAcoes: some View {
        VStack(spacing: 0) {
            linhaAcao(icone: "info.circle.fill", cor: Tema.azulClaro,
                      titulo: "Dá para liberar \(formatar(modelo.liberavel))",
                      subtitulo: "\(modelo.limpaveis.count) locais conhecidos — caches, logs, SDKs e Docker",
                      botao: "Revisar limpeza") {
                secao = .limpeza
            }
            divisor
            linhaRevisao
            divisor
            linhaPermissoes
            divisor
            linhaDocker
            divisor
            linhaAcao(icone: "hand.raised.fill", cor: Tema.azulClaro,
                      titulo: "Tudo fica neste Mac",
                      subtitulo: "Sem telemetria e sem enviar dados para a internet")
        }
        .cartao(14)
    }

    private var divisor: some View {
        Rectangle()
            .fill(Tema.borda.opacity(0.55))
            .frame(height: 1)
            .padding(.horizontal, 18)
    }

    private func linhaAcao(icone: String, cor: Color, titulo: String, subtitulo: String,
                           botao: String? = nil, acao: (() -> Void)? = nil) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icone)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(cor)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(titulo)
                    .font(.faxina(13.5, peso: .medium))
                    .foregroundStyle(Tema.texto)
                Text(subtitulo)
                    .font(.faxinaLegenda)
                    .foregroundStyle(Tema.textoSecundario)
                    .lineLimit(2)
            }
            Spacer(minLength: 12)
            if let botao, let acao {
                Button(botao) { acao() }
                    .buttonStyle(BotaoSecundario())
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
    }

    @ViewBuilder
    private var linhaRevisao: some View {
        if modelo.revisaoItens.isEmpty {
            linhaAcao(icone: "checkmark.circle.fill", cor: Tema.verde,
                      titulo: "Nada para revisar manualmente",
                      subtitulo: "Dados sensíveis aparecem aqui sem serem apagados")
        } else {
            let n = modelo.revisaoItens.count
            linhaAcao(icone: "eye.fill", cor: Tema.ciano,
                      titulo: "\(n) \(n == 1 ? "item" : "itens") para revisar manualmente",
                      subtitulo: "Backups, Mail e Fotos — o FaxinaMac não apaga",
                      botao: "Revisar") {
                secao = .revisao
            }
        }
    }

    @ViewBuilder
    private var linhaPermissoes: some View {
        if modelo.temSemPermissao {
            linhaAcao(icone: "exclamationmark.triangle.fill", cor: Tema.laranja,
                      titulo: "Acesso Total ao Disco recomendado",
                      subtitulo: "\(modelo.semPermissaoCount) \(modelo.semPermissaoCount == 1 ? "local não pôde ser medido" : "locais não puderam ser medidos")",
                      botao: "Abrir Ajustes") {
                abrirAjustesDisco()
            }
        } else {
            linhaAcao(icone: "checkmark.circle.fill", cor: Tema.verde,
                      titulo: "Permissões em dia",
                      subtitulo: "Todas as pastas conhecidas podem ser medidas")
        }
    }

    @ViewBuilder
    private var linhaDocker: some View {
        switch modelo.estadoDocker {
        case .naoInstalado:
            linhaAcao(icone: "shippingbox.fill", cor: Tema.textoTerciario,
                      titulo: "Docker não instalado",
                      subtitulo: "Nada para limpar no Docker")
        case .parado(let mensagem):
            linhaAcao(icone: "exclamationmark.triangle.fill", cor: Tema.laranja,
                      titulo: "Docker não está rodando",
                      subtitulo: mensagem,
                      botao: "Abrir Docker") {
                abrirDocker()
            }
        case .erro(let mensagem):
            linhaAcao(icone: "exclamationmark.triangle.fill", cor: Tema.laranja,
                      titulo: "Docker pede atenção",
                      subtitulo: mensagem)
        case .ok(let quantidade):
            if quantidade > 0 {
                linhaAcao(icone: "shippingbox.fill", cor: Tema.verde,
                          titulo: "Docker em dia",
                          subtitulo: "\(quantidade) \(quantidade == 1 ? "item" : "itens") de containers, imagens e volumes para revisar")
            } else {
                linhaAcao(icone: "checkmark.circle.fill", cor: Tema.verde,
                          titulo: "Docker em dia",
                          subtitulo: "Nenhum resíduo encontrado no Docker")
            }
        }
    }

    private var metricas: some View {
        let usado = max(modelo.disco - modelo.livre, 0)
        let usoDisco: Double? = modelo.disco > 0
            ? min(max(Double(usado) / Double(modelo.disco), 0), 1)
            : nil
        let liberavelDoSujo: Double? = modelo.disco > 0 && usado > 0
            ? min(max(Double(modelo.liberavel) / Double(usado), 0), 1)
            : nil
        let selecionadoDoLiberavel: Double? = modelo.liberavel > 0
            ? min(max(Double(modelo.total) / Double(modelo.liberavel), 0), 1)
            : nil
        return HStack(spacing: 12) {
            CartaoMetrica(
                icone: "internaldrive.fill",
                titulo: "Disco",
                valor: modelo.disco > 0 ? "\(formatar(modelo.livre)) livres" : "indisponível",
                percentual: usoDisco,
                textoPercentual: usoDisco.map { "\(Int(($0 * 100).rounded()))%" },
                legenda: modelo.disco > 0 ? "\(formatar(usado)) usados de \(formatar(modelo.disco))" : "Não foi possível ler o volume",
                cor: Tema.azulClaro
            )
            CartaoMetrica(
                icone: "sparkles",
                titulo: "Liberável",
                valor: formatar(modelo.liberavel),
                percentual: liberavelDoSujo,
                textoPercentual: liberavelDoSujo.map { "\(Int(($0 * 100).rounded()))%" },
                legenda: "\(modelo.limpaveis.count) locais com possível limpeza",
                cor: Tema.verde
            )
            CartaoMetrica(
                icone: "checkmark.circle.fill",
                titulo: "Marcado",
                valor: formatar(modelo.total),
                percentual: selecionadoDoLiberavel,
                textoPercentual: selecionadoDoLiberavel.map { "\(Int(($0 * 100).rounded()))%" },
                legenda: "\(modelo.marcados.count) \(modelo.marcados.count == 1 ? "item selecionado" : "itens selecionados")",
                cor: Tema.laranja
            )
        }
    }
}

struct CartaoMetrica: View {
    let icone: String
    let titulo: String
    let valor: String
    let percentual: Double?
    let textoPercentual: String?
    let legenda: String
    let cor: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 7) {
                Image(systemName: icone)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Tema.textoSecundario)
                Text(titulo)
                    .font(.faxina(12.5, peso: .medium))
                    .foregroundStyle(Tema.texto)
                Spacer(minLength: 4)
                Text(textoPercentual ?? "—")
                    .font(.faxinaNumeroMedio)
                    .foregroundStyle(Tema.texto)
            }
            BarraProgresso(valor: percentual ?? 0, cor: cor)
            VStack(alignment: .leading, spacing: 1) {
                Text(valor)
                    .font(.faxinaLegendaMedio)
                    .foregroundStyle(Tema.texto)
                    .lineLimit(1)
                Text(legenda)
                    .font(.faxinaLegenda)
                    .foregroundStyle(Tema.textoSecundario)
                    .lineLimit(1)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cartao(12)
    }
}
