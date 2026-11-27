import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var preferences: Preferences
    @EnvironmentObject private var records: Records
    @Environment(\.dismiss) private var dismiss
    @State private var confirmReset = false
    var body: some View {
        NavigationStack {
            Form {
                Section(preferences.text("A tua experiência", "Your experience")) {
                    Picker(preferences.text("Idioma", "Language"), selection: $preferences.language) {
                        Text("Português (Portugal)").tag("pt"); Text("English").tag("en")
                    }
                    Picker(preferences.text("Aparência", "Appearance"), selection: $preferences.appearance) {
                        Label(preferences.text("Sistema", "System"), systemImage: "circle.lefthalf.filled").tag("system")
                        Label(preferences.text("Claro", "Light"), systemImage: "sun.max").tag("light")
                        Label(preferences.text("Escuro", "Dark"), systemImage: "moon").tag("dark")
                    }
                }
                Section(preferences.text("Recordes", "Records")) {
                    Button(preferences.text("Apagar recordes", "Reset records"), role: .destructive) { confirmReset = true }
                        .disabled(records.played == 0)
                }
                Section(preferences.text("Sobre o iVidiPoker", "About iVidiPoker")) {
                    HStack(spacing: 14) {
                        BrandMark(size: 44)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("iVidiPoker").font(.headline)
                            Text((Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0") + " · " + preferences.text("Duelo de Mãos", "Hand Duel"))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Text(preferences.text("Um jogo de cartas com as mãos do poker, a pontos. Não há apostas, fichas, compras nem dinheiro.",
                                          "A card game built on poker hands and played for points. There is no betting, no chips, no purchases and no money."))
                        .font(.footnote)
                    CreditLinks().padding(.vertical, 8)
                }
                Section(preferences.text("Privacidade", "Privacy")) {
                    Text(preferences.text("O jogo funciona todo neste dispositivo. Não há contas, publicidade nem rastreadores, e não recolhemos dados. Os recordes e as preferências ficam só aqui.",
                                          "The game runs entirely on this device. There are no accounts, ads or trackers, and no data is collected. Records and preferences stay here."))
                        .font(.footnote).foregroundStyle(.secondary)
                    Link(preferences.text("Política de privacidade", "Privacy policy"), destination: URL(string: "https://github.com/VidiPT89/iVidiPoker/blob/main/PRIVACY.md")!)
                    Link(preferences.text("Contactar o criador", "Contact the developer"), destination: URL(string: "mailto:ividi.dev@gmail.com")!)
                }
            }.formStyle(.grouped)
                .navigationTitle(preferences.text("Definições", "Settings"))
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button(preferences.text("Concluído", "Done")) { dismiss() } } }
                .confirmationDialog(preferences.text("Apagar os recordes?", "Reset your records?"), isPresented: $confirmReset, titleVisibility: .visible) {
                    Button(preferences.text("Apagar", "Reset"), role: .destructive) { records.reset() }
                    Button(preferences.text("Cancelar", "Cancel"), role: .cancel) {}
                }
        }.frame(minWidth: 320, minHeight: 500)
        #if os(macOS)
        .frame(width: 520, height: 620)
        #endif
    }
}

struct RulesView: View {
    @EnvironmentObject private var preferences: Preferences
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    Text(preferences.text("Duas cartas.\nUma montra.\nA melhor mão ganha.", "Two cards.\nOne market.\nBest hand wins.")).font(.system(size: 30, weight: .medium, design: .serif))
                    rule("01", preferences.text("As cartas", "The cards"),
                         preferences.text("Cada jogador recebe duas cartas privadas. As cinco cartas comuns abrem como no Texas Hold'em: três no flop, uma no turn e uma no river. A tua mão é a melhor combinação de cinco cartas entre as tuas duas e as cinco comuns.",
                                          "Each player gets two private cards. The five community cards open as in Texas Hold'em: three on the flop, one on the turn and one on the river. Your hand is the best five-card combination from your two cards and the five community cards."))
                    rule("02", preferences.text("A montra", "The market"),
                         preferences.text("Depois do flop, do turn e do river abre uma montra com uma carta a mais do que o número de jogadores. À vez, cada jogador pode trocar uma das suas cartas por uma da montra, ou ficar com as suas. A carta que levas já não está disponível para os outros, e a carta que largas sai do jogo. Quem escolhe primeiro roda em cada fase.",
                                          "After the flop, the turn and the river a market opens with one card more than there are players. In turn, each player may swap one of their cards for a market card, or keep their own. A card you take is gone for the others, and the card you drop leaves the game. The first to choose rotates every stage."))
                    rule("03", preferences.text("Os pontos", "Scoring"),
                         preferences.text("No fim de cada ronda a tua mão dá pontos, segundo a tabela abaixo. A melhor mão da mesa ganha mais \(DuelGame.winBonus) pontos (em caso de empate, todos os empatados). Ao fim de \(DuelGame.rounds) rondas, ganha quem tiver mais pontos.",
                                          "At the end of each round your hand scores points from the table below. The best hand at the table earns \(DuelGame.winBonus) more (all tied players if there is a tie). After \(DuelGame.rounds) rounds, the most points wins."))
                    rule("04", preferences.text("Sem apostas", "No betting"),
                         preferences.text("Não há fichas, apostas nem dinheiro de nenhum tipo. Os pontos servem só para o duelo e para os teus recordes.",
                                          "There are no chips, bets or money of any kind. Points only count for the duel and your records."))
                    Divider()
                    Text(preferences.text("Mãos e pontos", "Hands and points")).font(.headline)
                    ForEach(HandCategory.allCases.reversed(), id: \.self) { category in
                        HStack {
                            Text(preferences.category(category))
                            Spacer()
                            Text("\(category.points)").font(.body.monospacedDigit().bold()).foregroundStyle(Brand.amber)
                        }
                    }
                    Text(preferences.text("A sequência real é A K Q J 10 do mesmo naipe. O ás pode ser alto ou baixo (A 2 3 4 5).", "A royal flush is A K Q J 10 of one suit. The ace can be high or low (A 2 3 4 5)."))
                        .font(.caption).foregroundStyle(.secondary)
                }.padding(28)
            }.navigationTitle(preferences.text("Como jogar", "How to play"))
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button(preferences.text("Concluído", "Done")) { dismiss() } } }
        }.frame(minWidth: 320, minHeight: 530)
        #if os(macOS)
        .frame(width: 560, height: 680)
        #endif
    }
    private func rule(_ number: String, _ title: String, _ body: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack { Text(number).font(.caption.monospaced()).foregroundStyle(Brand.amber); Text(title).font(.headline) }
            Text(body).font(.subheadline).foregroundStyle(.secondary).lineSpacing(4)
        }
    }
}
