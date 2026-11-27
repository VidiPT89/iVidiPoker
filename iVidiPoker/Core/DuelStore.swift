import Foundation
import SwiftUI

/// Runs a game on the device: lets the computer players move with a short pause so their picks can be followed.
@MainActor final class DuelStore: ObservableObject {
    @Published private(set) var game: DuelGame?
    @Published var selectedMarket: Int?
    private var rng = SystemRandomNumberGenerator()
    private var botTask: Task<Void, Never>?
    private var bestHandThisGame: HandCategory = .highCard
    var records: Records?
    var reduceMotion = false

    static let opponentNames = ["Ana", "Duarte", "Leonor", "Miguel", "Rita"]

    func start(opponents: Int) {
        botTask?.cancel()
        let names = Array(Self.opponentNames.shuffled(using: &rng).prefix(min(max(opponents, 1), 5)))
        game = DuelGame(names: names, using: &rng)
        selectedMarket = nil
        bestHandThisGame = .highCard
        runBots()
    }

    func leave() {
        botTask?.cancel()
        game = nil
        selectedMarket = nil
    }

    /// The player swaps the selected market card for one of their private cards.
    func swap(holeIndex: Int) {
        guard var current = game, current.humanTurn, let market = selectedMarket else { return }
        current.pick(marketIndex: market, replacing: holeIndex)
        commit(current)
    }

    func keep() {
        guard var current = game, current.humanTurn else { return }
        current.pick(marketIndex: nil)
        commit(current)
    }

    func nextRound() {
        guard var current = game, current.state == .roundOver else { return }
        current.nextRound(using: &rng)
        commit(current)
    }

    private func commit(_ next: DuelGame) {
        selectedMarket = nil
        withAnimation(reduceMotion ? nil : .spring(duration: 0.35)) { game = next }
        if next.state != .drafting, let result = next.results.first(where: { $0.player == 0 }) {
            bestHandThisGame = max(bestHandThisGame, result.hand.category)
            if next.state == .gameOver {
                records?.record(score: next.human.score, won: next.winners.contains(0), bestHand: bestHandThisGame)
            }
        }
        runBots()
    }

    private func runBots() {
        botTask?.cancel()
        guard let current = game, current.state == .drafting, !current.humanTurn else { return }
        botTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(self?.reduceMotion == true ? 350 : 750))
            guard let self, !Task.isCancelled, var next = self.game, next.state == .drafting, !next.humanTurn else { return }
            if let move = DuelBot.choose(in: next, using: &self.rng) {
                next.pick(marketIndex: move.market, replacing: move.replacing)
            } else {
                next.pick(marketIndex: nil)
            }
            self.commit(next)
        }
    }

    #if DEBUG
    /// Screenshot scenes: `-scene market|result|final` prepares a fixed game state.
    func prepare(scene: String, opponents: Int = 3) {
        var seeded = SeededGenerator(seed: 2026)
        var next = DuelGame(names: Array(Self.opponentNames.prefix(opponents)), using: &seeded)
        func autoplay(until done: (DuelGame) -> Bool) {
            while !done(next) && next.state != .gameOver {
                if next.state == .roundOver { next.nextRound(using: &seeded); continue }
                if let move = DuelBot.choose(in: next, using: &seeded) { next.pick(marketIndex: move.market, replacing: move.replacing) }
                else { next.pick(marketIndex: nil) }
            }
        }
        switch scene {
        case "market":
            // A turn where one swap clearly improves the hand, so the preview shows something worth taking.
            func bestSwap(_ g: DuelGame) -> (market: Int, gain: Int) {
                let now = g.hand(of: 0).category.rawValue
                var best = (market: 0, gain: 0)
                for (m, card) in g.market.enumerated() { for slot in 0..<2 {
                    var hole = g.human.hole; hole[slot] = card
                    let gain = g.hand(of: 0, hole: hole).category.rawValue - now
                    if gain > best.gain { best = (m, gain) }
                }}
                return best
            }
            autoplay { $0.round >= 2 && $0.humanTurn && bestSwap($0).gain >= 1 }
            game = next
            selectedMarket = bestSwap(next).market
        case "result":
            autoplay { $0.round == 3 && $0.state == .roundOver }
            game = next
        case "final":
            autoplay { $0.state == .gameOver }
            game = next
        default: break
        }
    }
    #endif
}
