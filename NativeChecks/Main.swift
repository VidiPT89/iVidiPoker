import Foundation

/// Checks for the hand evaluator, the duel rules and the computer players. Run with scripts/check-native.sh.
@main struct NativeChecks {
    static func main() {
        var checks = 0
        func check(_ condition: @autoclosure () -> Bool, _ description: String) {
            guard condition() else { fatalError("FAILED: " + description) }
            checks += 1
        }
        func cards(_ text: String) -> [PlayingCard] {
            text.split(separator: " ").map { token in
                let suit = ["s": 0, "h": 1, "d": 2, "c": 3][String(token.last!)]!
                let rank = ["T": 10, "J": 11, "Q": 12, "K": 13, "A": 14][String(token.dropLast())] ?? Int(token.dropLast())!
                return PlayingCard(rank: rank, suit: suit)
            }
        }
        func category(_ text: String) -> HandCategory { HandEvaluator.best(cards(text)).category }

        // Hand evaluator
        check(PlayingCard.deck.count == 52 && Set(PlayingCard.deck).count == 52, "Full deck of unique cards")
        check(category("As Ks Qs Js Ts") == .royalFlush, "Royal flush")
        check(category("9h Kh Qh Jh Th") == .straightFlush, "Straight flush")
        check(category("Ad 2d 3d 4d 5d") == .straightFlush, "Ace-low straight flush is not royal")
        check(category("9s 9h 9d 9c 2s") == .quads, "Four of a kind")
        check(category("9s 9h 9d 4c 4s") == .fullHouse, "Full house")
        check(category("2c 7c 9c Jc Kc") == .flush, "Flush")
        check(category("Ah 2c 3d 4s 5h") == .straight, "Wheel straight")
        check(category("Th Jc Qd Ks Ah") == .straight, "Broadway straight")
        check(category("Qh Kc Ad 2s 3h") == .highCard, "No wrap-around straight")
        check(category("7s 7h 7d Kc 2s") == .trips, "Three of a kind")
        check(category("7s 7h Kd Kc 2s") == .twoPair, "Two pair")
        check(category("7s 7h Ad Kc 2s") == .pair, "Pair")
        check(category("7s 4h Ad Kc 2s") == .highCard, "High card")
        check(category("2s 3s 9h 9d 9c 4s 5s") == .trips, "Best of seven: trips beat nothing")
        check(category("2s 3s 9h 9d 6s 4s 5s") == .straightFlush, "Best of seven finds the straight flush")
        check(category("9h 9d 9c 4s 4h 4d 2c") == .fullHouse, "Two sets make a full house")
        check(category("Ah Ad") == .pair && category("Ah Ad As") == .trips, "Partial hands")
        let wheel = HandEvaluator.best(cards("Ah 2c 3d 4s 5h")), six = HandEvaluator.best(cards("2h 3c 4d 5s 6h"))
        check(wheel < six, "Wheel is the lowest straight")
        check(HandEvaluator.best(cards("As Ah Kd 7c 2s")) > HandEvaluator.best(cards("Ac Ad Qd 7h 2h")), "Kicker breaks a tie")
        check(HandEvaluator.best(cards("Ks Kh 3d 3c 9s")) > HandEvaluator.best(cards("Qs Qh Jd Jc As")), "Higher top pair wins two pair")
        check(HandEvaluator.best(cards("As Ah Kd 7c 2s")) == HandEvaluator.best(cards("Ac Ad Kh 7h 2h")), "Equal hands tie")
        check(HandCategory.allCases.map(\.points) == [0, 2, 5, 10, 15, 20, 25, 50, 75, 100], "Points table")
        check(HandValue(category: .pair, tiebreak: [14, 13, 12, 11]).strength < HandValue(category: .twoPair, tiebreak: [2, 3, 4]).strength, "Strength keeps category order")

        // Category counts over every five-card hand.
        var counts = [Int](repeating: 0, count: 10)
        let deck = PlayingCard.deck
        for a in 0..<48 { for b in a + 1..<49 { for c in b + 1..<50 { for d in c + 1..<51 { for e in d + 1..<52 {
            counts[HandEvaluator.evaluate([deck[a], deck[b], deck[c], deck[d], deck[e]]).category.rawValue] += 1
        }}}}}
        check(counts == [1_302_540, 1_098_240, 123_552, 54_912, 10_200, 5_108, 3_744, 624, 36, 4], "Exact counts of all 2,598,960 hands")

        // Duel rules
        for seed in UInt64(1)...200 {
            var rng = SeededGenerator(seed: seed)
            let opponents = Int(seed % 5) + 1
            var game = DuelGame(names: Array(["Ana", "Duarte", "Leonor", "Miguel", "Rita"].prefix(opponents)), using: &rng)
            let players = opponents + 1
            var rounds = 0
            while game.state != .gameOver {
                check(game.board.count == 3 && game.market.count == players + 1, "Round starts on the flop with a full market")
                var stages = 0
                while game.state == .drafting {
                    let stage = game.stage
                    check(game.board.count == 3 + stage, "Board grows one card per stage")
                    check(game.current == (game.round - 1 + stage) % players, "First pick rotates by round and stage")
                    var seen = Set(game.board + game.market)
                    for player in game.players { check(player.hole.count == 2, "Two private cards"); seen.formUnion(player.hole) }
                    check(seen.count == game.board.count + game.market.count + players * 2, "No card appears twice")
                    var picked = 0
                    while game.stage == stage && game.state == .drafting {
                        let before = game.market.count
                        if game.humanTurn {
                            if Bool.random(using: &rng) { game.pick(marketIndex: Int.random(in: 0..<before, using: &rng), replacing: Int.random(in: 0...1, using: &rng)) }
                            else { game.pick(marketIndex: nil) }
                        } else if let move = DuelBot.choose(in: game, using: &rng) {
                            check(move.market < before && move.replacing < 2, "Bot move is legal")
                            game.pick(marketIndex: move.market, replacing: move.replacing)
                        } else { game.pick(marketIndex: nil) }
                        picked += 1
                        check(picked <= players, "Each player picks once per stage")
                    }
                    check(picked == players, "Every player picks once per stage")
                    stages += 1
                }
                check(stages == 3, "Three markets per round")
                check(game.board.count == 5 && game.market.isEmpty, "Round ends with five community cards")
                check(game.results.count == players, "Everyone is scored")
                let best = game.results.map(\.hand).max()!
                for result in game.results {
                    check(result.points == result.hand.category.points, "Points follow the hand")
                    check(result.bonus == (result.hand == best ? DuelGame.winBonus : 0), "Bonus goes to the best hand, ties included")
                    check(result.hand == game.hand(of: result.player), "Result uses the final cards")
                }
                rounds += 1
                if game.state == .roundOver { game.nextRound(using: &rng) }
            }
            check(rounds == DuelGame.rounds, "Five rounds per duel")
            check(!game.winners.isEmpty && game.standings.first!.score == game.players.map(\.score).max(), "Standings and winners agree")
        }

        // A pick outside your turn or out of range does nothing.
        var rng = SeededGenerator(seed: 7)
        var game = DuelGame(names: ["Ana"], using: &rng)
        let market = game.market, hole = game.human.hole
        game.pick(marketIndex: 99, replacing: 0)
        check(game.market == market && game.human.hole == hole && game.turn == 0, "Invalid pick is ignored")
        game.pick(marketIndex: 0, replacing: 1)
        check(game.human.hole == [hole[0], market[0]] && game.picks.last?.discarded == hole[1], "Swap replaces the chosen card")
        check(!game.market.contains(market[0]), "A taken card leaves the market")

        // Computer players
        let board = cards("2h 7d Kc")
        check(DuelBot.estimate(hole: cards("Kd Ks"), board: board, cardsToCome: 2) > DuelBot.estimate(hole: cards("Kd 3s"), board: board, cardsToCome: 2), "Trips beat a pair")
        check(DuelBot.estimate(hole: cards("Ah 5h"), board: cards("2h 7h Kc"), cardsToCome: 2) > DuelBot.estimate(hole: cards("Ac 5d"), board: cards("2h 7h Kc"), cardsToCome: 2), "Flush draw is worth something")
        check(DuelBot.estimate(hole: cards("Ah 5h"), board: cards("2h 7h Kc 9s 3d"), cardsToCome: 0) == HandEvaluator.best(cards("Ah 5h 2h 7h Kc 9s 3d")).strength, "No draw value on the river")
        var botWins = 0
        for seed in UInt64(1000)...1400 {
            var r = SeededGenerator(seed: seed)
            var g = DuelGame(names: ["Ana"], using: &r)
            // Seat 0 never swaps; seat 1 plays the bot. Over many rounds the bot should finish ahead.
            while g.state == .drafting {
                if g.humanTurn { g.pick(marketIndex: nil) }
                else if let move = DuelBot.choose(in: g, using: &r) { g.pick(marketIndex: move.market, replacing: move.replacing) }
                else { g.pick(marketIndex: nil) }
            }
            if g.results[1].hand > g.results[0].hand { botWins += 1 }
        }
        check(botWins > 300, "The bot beats a player who never swaps most of the time (\(botWins)/401)")

        check(PlayingCard(rank: 14, suit: 1).spokenName(language: "pt") == "Ás de copas", "Portuguese card accessibility")
        check(PlayingCard(rank: 12, suit: 3).spokenName(language: "en") == "Queen of clubs", "English card accessibility")
        print("Native checks passed: \(checks) (bot beat a passive player in \(botWins)/401 rounds)")
    }
}
