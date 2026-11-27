import SwiftUI

struct DuelView: View {
    let game: DuelGame
    @EnvironmentObject private var preferences: Preferences
    @EnvironmentObject private var store: DuelStore
    var body: some View {
        GeometryReader { proxy in
            ScrollView { content(card: Self.cardWidth(for: proxy.size)) }
        }
    }

    /// Card width that fits five cards across and the board, market and hand down the screen.
    static func cardWidth(for size: CGSize) -> CGFloat {
        let width: CGFloat = min(size.width, 1000)
        let byWidth: CGFloat = (width - 118) / 7.2
        let byHeight: CGFloat = (size.height - 420) / 4.8
        return min(110, max(44, min(byWidth, byHeight)))
    }

    private func content(card: CGFloat) -> some View {
        VStack(spacing: 14) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 20) { header.fixedSize(); scoreboard }
                VStack(spacing: 14) { header; scoreboard }
            }
            boardPanel(card: card)
            stagePanels(card: card)
        }
        .padding(.horizontal, 20).padding(.vertical, 14)
        .frame(maxWidth: 1000).frame(maxWidth: .infinity)
    }

    @ViewBuilder private func stagePanels(card: CGFloat) -> some View {
        if game.state == .drafting {
            marketPanel(card: card)
            handPanel(card: card * 1.1)
        } else {
            resultsPanel(card: card * 0.8)
        }
    }

    // MARK: Header and scores

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(preferences.text("Ronda \(game.round) de \(DuelGame.rounds)", "Round \(game.round) of \(DuelGame.rounds)"))
                .font(.system(.title2, design: .serif))
            Spacer()
            if game.state == .drafting {
                Text(preferences.stage(game.stage).uppercased()).font(.caption.weight(.bold)).tracking(2)
                    .padding(.horizontal, 10).padding(.vertical, 5).background(Brand.amber.opacity(0.15), in: Capsule()).foregroundStyle(Brand.amber)
            }
        }
    }

    private var scoreboard: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(game.players) { player in
                    let active = game.current == player.id
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            if active { Circle().fill(Brand.amber).frame(width: 7, height: 7) }
                            Text(preferences.playerName(player)).font(.subheadline.weight(.semibold)).lineLimit(1)
                        }
                        Text("\(player.score)").font(.system(.title3, design: .rounded, weight: .bold)).monospacedDigit()
                            .contentTransition(.numericText())
                    }
                    .padding(.horizontal, 14).padding(.vertical, 10).frame(minWidth: 86, alignment: .leading)
                    .background(active ? Brand.amber.opacity(0.14) : Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(active ? Brand.amber.opacity(0.6) : .clear))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(preferences.playerName(player)), \(player.score) \(preferences.text("pontos", "points"))")
                }
            }
        }
    }

    // MARK: Board

    private func boardPanel(card: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(preferences.text("Cartas comuns", "Community cards")).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            HStack(spacing: 10) {
                ForEach(0..<5, id: \.self) { index in
                    if index < game.board.count { CardFace(card: game.board[index], width: card).transition(.scale.combined(with: .opacity)) }
                    else { CardSlot(width: card) }
                }
            }.frame(maxWidth: .infinity)
        }.panel(20)
    }

    // MARK: Market

    private func marketPanel(card: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(preferences.text("Montra", "Market")).font(.headline)
                Spacer()
                Text(statusText).font(.subheadline).foregroundStyle(game.humanTurn ? Brand.amber : .secondary)
            }
            HStack(spacing: 10) {
                ForEach(Array(game.market.enumerated()), id: \.element.id) { index, item in
                    let selected = store.selectedMarket == index
                    Button { store.selectedMarket = selected ? nil : index } label: {
                        CardFace(card: item, width: card)
                            .overlay(RoundedRectangle(cornerRadius: card * 0.12).strokeBorder(Brand.amber, lineWidth: selected ? 3 : 0))
                            .offset(y: selected ? -8 : 0)
                    }
                    .buttonStyle(.plain).allowsHitTesting(game.humanTurn)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                    .accessibilityHint(preferences.text("Seleciona esta carta para trocar", "Selects this card to swap"))
                }
            }.frame(maxWidth: .infinity).padding(.top, 8).opacity(game.humanTurn ? 1 : 0.75)
            if !stagePicks.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(Array(stagePicks.enumerated()), id: \.offset) { _, event in
                        Text(pickText(event)).font(.footnote).foregroundStyle(.secondary)
                    }
                }
            }
        }.panel(20)
    }

    private var statusText: String {
        guard let current = game.current else { return "" }
        if game.humanTurn {
            return store.selectedMarket == nil
                ? preferences.text("A tua vez: escolhe uma carta ou fica com as tuas", "Your turn: pick a card or keep yours")
                : preferences.text("Agora toca na carta tua que sai", "Now tap the card of yours to replace")
        }
        return preferences.text("\(game.players[current].name) está a escolher…", "\(game.players[current].name) is choosing…")
    }

    /// Moves made since the current market opened.
    private var stagePicks: [PickEvent] { Array(game.picks.suffix(game.turn)) }

    private func pickText(_ event: PickEvent) -> String {
        let name = preferences.playerName(game.players[event.player])
        guard let taken = event.taken else { return preferences.text("\(name) ficou com as suas cartas", "\(name) kept their cards") }
        return event.player == 0
            ? preferences.text("Tu levaste \(taken.short) e largaste \(event.discarded?.short ?? "")", "You took \(taken.short) and dropped \(event.discarded?.short ?? "")")
            : preferences.text("\(name) levou \(taken.short)", "\(name) took \(taken.short)")
    }

    // MARK: Your hand

    private func handPanel(card: CGFloat) -> some View {
        let current = game.hand(of: 0)
        let selectedCard = store.selectedMarket.flatMap { game.market.indices.contains($0) ? game.market[$0] : nil }
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text(preferences.text("As tuas cartas", "Your cards")).font(.headline)
                Spacer()
                Text("\(preferences.category(current.category)) · \(current.category.points) \(preferences.text("pts", "pts"))")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Brand.amber)
            }
            HStack(alignment: .top, spacing: 18) {
                ForEach(Array(game.human.hole.enumerated()), id: \.element.id) { index, item in
                    VStack(spacing: 8) {
                        Button { store.swap(holeIndex: index) } label: {
                            CardFace(card: item, width: card)
                                .overlay {
                                    if selectedCard != nil {
                                        RoundedRectangle(cornerRadius: card * 0.12).strokeBorder(Brand.amber, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                                        Image(systemName: "arrow.triangle.2.circlepath").font(.system(size: card * 0.22, weight: .bold))
                                            .foregroundStyle(Brand.ink).padding(card * 0.08).background(Brand.gradient, in: Circle())
                                            .offset(y: card * 0.45)
                                    }
                                }
                        }
                        .buttonStyle(.plain).allowsHitTesting(selectedCard != nil && game.humanTurn)
                        .accessibilityHint(selectedCard == nil ? "" : preferences.text("Troca esta carta pela carta escolhida da montra", "Swaps this card for the chosen market card"))
                        if let selectedCard {
                            let result = swappedHand(index, selectedCard)
                            Text(preferences.text("Fica: ", "Gives: ") + preferences.category(result.category))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(result > current ? Brand.amber : .secondary)
                                .multilineTextAlignment(.center).frame(width: card * 1.6)
                        }
                    }
                }
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 10) {
                    Button { store.keep() } label: { Text(preferences.text("Ficar com as minhas", "Keep my cards")) }
                        .buttonStyle(GoldButton(secondary: true)).frame(maxWidth: 220)
                        .disabled(!game.humanTurn)
                    Text(preferences.text("Melhor mão da ronda: +\(DuelGame.winBonus)", "Best hand of the round: +\(DuelGame.winBonus)"))
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        }.panel(20)
    }

    private func swappedHand(_ index: Int, _ card: PlayingCard) -> HandValue {
        var hole = game.human.hole
        hole[index] = card
        return game.hand(of: 0, hole: hole)
    }

    // MARK: Results

    private func resultsPanel(card: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(game.state == .gameOver ? finalTitle : preferences.text("Fim da ronda", "End of round"))
                .font(.system(.title2, design: .serif))
            ForEach(game.results.sorted { $0.hand > $1.hand }, id: \.player) { result in
                let player = game.players[result.player]
                HStack(spacing: 12) {
                    HStack(spacing: 4) { ForEach(player.hole) { CardFace(card: $0, width: card * 0.7) } }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(preferences.playerName(player)).font(.subheadline.weight(.semibold))
                        Text(preferences.category(result.hand.category)).font(.footnote).foregroundStyle(.secondary)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("+\(result.total)").font(.system(.title3, design: .rounded, weight: .bold)).foregroundStyle(result.bonus > 0 ? Brand.amber : .primary)
                        if result.bonus > 0 { Text(preferences.text("melhor mão", "best hand")).font(.caption2).foregroundStyle(Brand.amber) }
                    }
                }
                .padding(10)
                .background(player.human ? Brand.amber.opacity(0.08) : .clear, in: RoundedRectangle(cornerRadius: 12))
                .accessibilityElement(children: .combine)
            }
            if game.state == .gameOver {
                Divider()
                ForEach(Array(game.standings.enumerated()), id: \.element.id) { place, player in
                    HStack {
                        Text("\(place + 1).").font(.body.monospacedDigit()).foregroundStyle(Brand.amber).frame(width: 28, alignment: .leading)
                        Text(preferences.playerName(player))
                        Spacer()
                        Text("\(player.score) \(preferences.text("pts", "pts"))").font(.system(.body, design: .rounded, weight: .bold)).monospacedDigit()
                    }
                }
                HStack(spacing: 12) {
                    Button { store.leave() } label: { Text(preferences.text("Menu", "Menu")) }.buttonStyle(GoldButton(secondary: true))
                    Button { store.start(opponents: game.players.count - 1) } label: { Label(preferences.text("Jogar outra vez", "Play again"), systemImage: "arrow.clockwise") }
                        .buttonStyle(GoldButton()).keyboardShortcut(.defaultAction)
                }.padding(.top, 6)
            } else {
                Button { store.nextRound() } label: { Label(preferences.text("Próxima ronda", "Next round"), systemImage: "arrow.right") }
                    .buttonStyle(GoldButton()).keyboardShortcut(.defaultAction).padding(.top, 6)
            }
        }.panel(20)
    }

    private var finalTitle: String {
        let winners = game.winners
        if winners == [0] { return preferences.text("Ganhaste o duelo!", "You won the duel!") }
        if winners.contains(0) { return preferences.text("Empate no primeiro lugar", "Tied for first place") }
        let names = winners.map { game.players[$0].name }.joined(separator: " & ")
        return preferences.text("\(names) ganhou o duelo", "\(names) won the duel")
    }
}

struct CardSlot: View {
    let width: CGFloat
    var body: some View {
        RoundedRectangle(cornerRadius: width * 0.12)
            .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
            .foregroundStyle(.primary.opacity(0.2))
            .frame(width: width, height: width * 1.43)
            .accessibilityHidden(true)
    }
}
