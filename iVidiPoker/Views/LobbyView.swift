import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var preferences: Preferences
    @EnvironmentObject private var records: Records
    @EnvironmentObject private var store: DuelStore
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                HStack {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(preferences.text("DUELO DE MÃOS", "HAND DUEL")).font(.caption.weight(.bold)).tracking(3).foregroundStyle(Brand.amber)
                        Text(preferences.text("Faz a melhor mão.", "Build the best hand."))
                            .font(.system(size: 40, weight: .medium, design: .serif))
                        Text(preferences.text("Cartas de Texas Hold'em, sem apostas. Escolhe as cartas certas antes dos adversários.",
                                              "Texas Hold'em cards, no betting. Grab the right cards before your opponents do."))
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 12)
                    CardFan().frame(width: 200).scaleEffect(0.7)
                }.padding(.vertical, 8)
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 20) { newDuel.frame(minWidth: 340); recordsPanel.frame(minWidth: 260) }
                    VStack(spacing: 20) { newDuel; recordsPanel }
                }
                howItWorks
                CreditLinks().frame(maxWidth: .infinity).padding(.top, 8)
            }.padding(24).frame(maxWidth: 1000).frame(maxWidth: .infinity)
        }
    }
    private var newDuel: some View {
        VStack(alignment: .leading, spacing: 18) {
            Image(systemName: "suit.spade.fill").font(.title).foregroundStyle(Brand.amber)
            Text(preferences.text("Novo duelo", "New duel")).font(.system(.title, design: .serif))
            Text(preferences.text("5 rondas contra o computador. Ganha quem somar mais pontos.", "5 rounds against the computer. Most points wins."))
                .foregroundStyle(.secondary)
            Stepper(value: $preferences.opponents, in: 1...5) {
                HStack {
                    Text(preferences.text("Adversários", "Opponents"))
                    Spacer()
                    Text("\(preferences.opponents)").font(.system(.title3, design: .rounded, weight: .bold)).foregroundStyle(Brand.amber).monospacedDigit()
                }
            }
            Button { store.start(opponents: preferences.opponents) } label: { Label(preferences.text("Jogar", "Play"), systemImage: "play.fill") }
                .buttonStyle(GoldButton()).keyboardShortcut(.defaultAction)
        }.frame(maxWidth: .infinity, alignment: .leading).panel()
    }
    private var recordsPanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            Image(systemName: "trophy.fill").font(.title).foregroundStyle(Brand.amber)
            Text(preferences.text("Os teus recordes", "Your records")).font(.system(.title, design: .serif))
            stat(preferences.text("Duelos jogados", "Duels played"), "\(records.played)")
            stat(preferences.text("Vitórias", "Wins"), "\(records.won)")
            stat(preferences.text("Melhor pontuação", "Best score"), "\(records.bestScore)")
            stat(preferences.text("Melhor mão", "Best hand"), records.bestHand < 0 ? "—" : preferences.category(HandCategory(rawValue: records.bestHand) ?? .highCard))
        }.frame(maxWidth: .infinity, alignment: .leading).panel()
    }
    private func stat(_ title: String, _ value: String) -> some View {
        HStack { Text(title).foregroundStyle(.secondary); Spacer(); Text(value).font(.system(.body, design: .rounded, weight: .semibold)).monospacedDigit() }
    }
    private var howItWorks: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(preferences.text("Como funciona", "How it works")).font(.headline)
            step("1", preferences.text("Recebes duas cartas privadas e abrem-se as cartas comuns: flop, turn e river.", "You get two private cards while the community cards open: flop, turn and river."))
            step("2", preferences.text("Depois de cada fase há uma montra de cartas. À vez, cada jogador pode trocar uma das suas cartas por uma da montra.", "After each stage a market of cards opens. In turn, each player may swap one of their cards for a market card."))
            step("3", preferences.text("No fim da ronda, a tua melhor mão de cinco cartas dá pontos. A melhor mão da mesa ganha mais \(DuelGame.winBonus).", "At the end of the round your best five-card hand scores points. The best hand at the table earns \(DuelGame.winBonus) more."))
            Text(preferences.text("Sem apostas, fichas ou dinheiro: só pontos.", "No betting, chips or money: just points.")).font(.footnote).foregroundStyle(.secondary)
        }.frame(maxWidth: .infinity, alignment: .leading).panel()
    }
    private func step(_ number: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(number).font(.caption.monospaced().bold()).foregroundStyle(Brand.ink).frame(width: 24, height: 24).background(Brand.gradient, in: Circle())
            Text(text).font(.subheadline)
        }
    }
}
