import Foundation

@main struct NativeChecks {
    static func main() throws {
        var checks = 0
        func check(_ condition: @autoclosure () -> Bool, _ description: String) {
            guard condition() else { fatalError(description) }
            checks += 1
        }
        func cards(_ text: String) -> [PlayingCard] {
            text.split(separator: " ").map { v in
                PlayingCard(rank: Array("23456789TJQKA").firstIndex(of: v.first!)! + 2, suit: Array("shdc").firstIndex(of: v.last!)!)
            }
        }
        // Hand ranking, wheel and kickers (same cases as server/test/poker.test.js).
        let order = ["As Kd 9c 7h 3s", "As Ad Kc 9h 3s", "As Ad Kc Kh 3s", "As Ad Ac 9h 3s", "As 2d 3c 4h 5s", "As Ts 9s 7s 3s", "As Ad Ac 9h 9s", "As Ad Ac Ah 3s", "9s Ts Js Qs Ks"]
        let values = order.map { HandRank.best(cards($0)) }
        for i in 1..<values.count { check(values[i] > values[i - 1], "Hand order \(order[i])") }
        for (i, value) in values.enumerated() { check(HandRank.category(value) == i, "Category of \(order[i])") }
        check(HandRank.best(cards("2s 3d 4c 5h 6s")) > HandRank.best(cards("As 2d 3c 4h 5s")), "Six-high straight beats the wheel")
        check(HandRank.best(cards("As Ad Kc 9h 3s")) > HandRank.best(cards("As Ad Qc Jh 9s")), "Kicker decides")
        check(HandRank.best(cards("As Ks Qs Js Ts 2d 3d")) == HandRank.best(cards("As Ks Qs Js Ts")), "Seven cards use the best five")
        check(HandRank.best(cards("As Ad Ac Ks Kd Kc 2h")) > HandRank.best(cards("Ks Kd Kc Qs Qd 2s 3h")), "Best full house")
        // Deck.
        for _ in 0..<20 { check(Set(Room.deck().map { $0.rank * 10 + $0.suit }).count == 52, "52 unique cards") }
        // Heads-up: the dealer posts the small blind and acts first preflop.
        var duel = Room(host: "you", name: "You", bots: ["Aurora"])
        try duel.start("you", now: 0)
        check(duel.actor == duel.dealer && duel.players[duel.dealer].bet == 10, "Heads-up blinds")
        check(duel.snapshot(for: "you").players[1].cards.isEmpty, "Opponent cards stay private")
        // Rejected moves leave the table unchanged.
        var copy = duel
        let otherID = duel.players[duel.actor == 0 ? 1 : 0].id
        do { try copy.act(otherID, "call", amount: 0, version: copy.version); check(false, "Out-of-turn move accepted") } catch { check(error as? GameError == GameError(code: "not_your_turn"), "Out-of-turn move rejected") }
        // Many hands between bots keep every chip.
        for opponents in 1...5 {
            var room = Room(host: "you", name: "You", bots: Array(["A", "B", "C", "D", "E"].prefix(opponents)))
            room.players[0].bot = true // Let the computer play the person's seat too.
            for _ in 0..<300 {
                if room.players.filter({ $0.stack > 0 }).count < 2 { for i in room.players.indices { room.players[i].stack = 2000 } }
                try room.start("you", now: 0)
                var moves = 0
                while !room.betweenHands { _ = try room.tick(now: .infinity); moves += 1; check(moves < 500, "Hand finishes") }
                check(room.players.reduce(0) { $0 + $1.stack } % 2000 == 0, "Chips are conserved")
                check(room.phase == "showdown" && !room.winners.isEmpty, "Settled hand has a winner")
            }
        }
        // Raise shortcuts.
        var three = Room(host: "you", name: "You", bots: ["A", "B"])
        try three.start("you", now: 0)
        let view = three.snapshot(for: "you")
        let me = view.players[0]
        check(view.suggestedRaise(for: me, fraction: 0) == min(me.bet + me.stack, view.currentBet + view.minRaise), "Quick raise respects the minimum")
        let short = Seat(id: "short", name: "Short", stack: 30, bet: 0, folded: false, bot: false, cards: [])
        check(view.suggestedRaise(for: short, fraction: 1) == 30, "Quick raise is capped at the stack")
        // A saved table restores.
        let restored = try JSONDecoder().decode(Room.self, from: JSONEncoder().encode(three))
        check(restored.version == three.version && restored.players.map(\.cards) == three.players.map(\.cards), "Saved table restores")
        check(PlayingCard(rank: 14, suit: 1).spokenName(language: "pt") == "Ás de copas", "Portuguese card accessibility")
        check(PlayingCard(rank: 12, suit: 3).spokenName(language: "en") == "Queen of clubs", "English card accessibility")
        print("Native checks passed: \(checks)")
    }
}
