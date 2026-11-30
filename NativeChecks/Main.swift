import Foundation

@main struct NativeChecks {
    static func main() throws {
        var checks = 0
        func check(_ condition: @autoclosure () -> Bool, _ description: String) {
            guard condition() else { fatalError(description) }
            checks += 1
        }
        func rejects(_ code: String, _ description: String, _ move: () throws -> Void) {
            do { try move(); check(false, description) } catch { check(error as? GameError == GameError(code: code), description) }
        }
        func cards(_ text: String) -> [PlayingCard] {
            text.split(separator: " ").map { v in
                PlayingCard(rank: Array("23456789TJQKA").firstIndex(of: v.first!)! + 2, suit: Array("shdc").firstIndex(of: v.last!)!)
            }
        }
        /// A table whose seats are "a", "1", "2"…, like the original server tests.
        func table(_ n: Int = 3) -> Room {
            var room = Room(host: "a", name: "A", bots: (1..<n).map { "Player \($0)" })
            for i in 1..<n { room.players[i].id = String(i); room.players[i].bot = false }
            return room
        }
        func chips(_ r: Room) -> Int { r.players.reduce(0) { $0 + $1.stack + (r.phase == "showdown" ? 0 : $1.total) } }
        func id(_ r: Room) -> String { r.players[r.actor].id }

        // Hand ranking: every category, the wheel and kickers.
        let order = ["As Kd 9c 7h 3s", "As Ad Kc 9h 3s", "As Ad Kc Kh 3s", "As Ad Ac 9h 3s", "As 2d 3c 4h 5s", "As Ts 9s 7s 3s", "As Ad Ac 9h 9s", "As Ad Ac Ah 3s", "9s Ts Js Qs Ks"]
        let values = order.map { HandRank.best(cards($0)) }
        for i in 1..<values.count { check(values[i] > values[i - 1], "Hand order \(order[i])") }
        for (i, value) in values.enumerated() { check(HandRank.category(value) == i, "Category of \(order[i])") }
        check(HandRank.best(cards("2s 3d 4c 5h 6s")) > HandRank.best(cards("As 2d 3c 4h 5s")), "Six-high straight beats the wheel")
        check(HandRank.best(cards("As Ad Kc 9h 3s")) > HandRank.best(cards("As Ad Qc Jh 9s")), "Kicker decides")
        check(HandRank.best(cards("As Ks Qs Js Ts 2d 3d")) == HandRank.best(cards("As Ks Qs Js Ts")), "Seven cards use the best five")
        check(HandRank.best(cards("As Ad Ac Ks Kd Kc 2h")) > HandRank.best(cards("Ks Kd Kc Qs Qd 2s 3h")), "Best full house")

        // Every five-card hand: 2,598,960 hands with the textbook count in each category.
        let deck = (0..<52).map { PlayingCard(rank: $0 % 13 + 2, suit: $0 / 13) }
        var counts = Array(repeating: 0, count: 9)
        for a in 0..<48 { for b in (a+1)..<49 { for c in (b+1)..<50 { for d in (c+1)..<51 { for e in (d+1)..<52 {
            counts[HandRank.category(HandRank.five([deck[a], deck[b], deck[c], deck[d], deck[e]]))] += 1
        } } } } }
        check(counts == [1_302_540, 1_098_240, 123_552, 54_912, 10_200, 5_108, 3_744, 624, 40], "Exhaustive category counts \(counts)")

        // Deck.
        for _ in 0..<20 { check(Set(Room.deck().map { $0.rank * 10 + $0.suit }).count == 52, "52 unique cards") }

        // Heads-up: the dealer posts the small blind, acts first preflop and last after the flop.
        var duel = table(2)
        try duel.start("a", now: 0)
        check(duel.actor == duel.dealer && duel.players[duel.dealer].bet == 10, "Heads-up blinds")
        try duel.act(id(duel), "call", amount: 0, version: duel.version, now: 0)
        try duel.act(id(duel), "check", amount: 0, version: duel.version, now: 0)
        check(duel.phase == "flop" && duel.actor != duel.dealer && duel.board.count == 3, "Heads-up order after the flop")

        // Private projection.
        var three = table()
        try three.start("a", now: 0)
        check(three.snapshot(for: "a").players[0].cards.count == 2 && three.snapshot(for: "a").players[1].cards.isEmpty, "Opponent cards stay private")

        // Rejected moves: out of turn, stale, illegal check, undersized raise. The store applies moves to a copy.
        var copy = three
        let actor = id(copy)
        let other = copy.players.first { $0.id != actor }!.id
        rejects("not_your_turn", "Out-of-turn move") { try copy.act(other, "call", amount: 0, version: copy.version) }
        rejects("stale_state", "Stale version") { try copy.act(actor, "call", amount: 0, version: copy.version - 1) }
        rejects("must_call", "Check facing a bet") { try copy.act(actor, "check", amount: 0, version: copy.version) }
        rejects("raise_too_small", "Undersized raise") { try copy.act(actor, "raise", amount: 21, version: copy.version) }

        // The big blind keeps the option after callers.
        var option = table()
        try option.start("a", now: 0)
        try option.act(id(option), "call", amount: 0, version: option.version, now: 0)
        try option.act(id(option), "call", amount: 0, version: option.version, now: 0)
        check(option.phase == "preflop" && option.players[option.actor].bet == 20, "Big blind option")
        try option.act(id(option), "raise", amount: 60, version: option.version, now: 0)
        check(option.currentBet == 60, "Big blind can raise")

        // A short all-in does not reopen raising for players who already acted.
        var short = table()
        short.players[2].stack = 30
        try short.start("a", now: 0)
        try short.act("a", "call", amount: 0, version: short.version, now: 0)
        try short.act("1", "call", amount: 0, version: short.version, now: 0)
        try short.act("2", "raise", amount: 30, version: short.version, now: 0)
        check(!short.snapshot(for: "a").canRaise, "Short all-in keeps raising closed")
        rejects("raise_not_reopened", "Raise after a short all-in") { try short.act("a", "raise", amount: 60, version: short.version) }
        try short.act("a", "call", amount: 0, version: short.version, now: 0)
        try short.act("1", "call", amount: 0, version: short.version, now: 0)
        check(short.phase == "flop", "Betting closes after the short all-in is called")

        // All-in runout and side pots keep every chip.
        var allIn = table()
        allIn.players[0].stack = 100; allIn.players[1].stack = 200; allIn.players[2].stack = 300
        try allIn.start("a", now: 0)
        try allIn.act("a", "raise", amount: 100, version: allIn.version, now: 0)
        try allIn.act("1", "raise", amount: 200, version: allIn.version, now: 0)
        try allIn.act("2", "call", amount: 0, version: allIn.version, now: 0)
        check(allIn.phase == "showdown" && allIn.board.count == 5 && chips(allIn) == 600, "All-in runout")
        check(allIn.snapshot(for: "a").runoutFrom == 0, "A preflop all-in runs out the whole board")
        var normal = table(); try normal.start("a", now: 0)
        check(normal.snapshot(for: "a").runoutFrom == 5, "No runout in a normal hand")

        // Main and side pots, with the uncalled excess returned separately.
        var pots = table()
        pots.board = cards("2s 3d 7c 9h Js")
        for (i, hand) in ["As Ad", "Ks Kd", "Qs Qd"].enumerated() { pots.players[i].cards = cards(hand); pots.players[i].total = [100, 200, 300][i]; pots.players[i].stack = 0 }
        pots.settle(now: 0)
        check(pots.players.map(\.stack) == [300, 200, 100], "Side pot awards")
        check(!pots.winners.contains { $0.id == "2" } && pots.refunds.map(\.amount) == [100], "Uncalled bet is a refund")

        // Ties split pots and odd chips go first to the left of the dealer.
        var tie = table()
        tie.board = cards("As Ks Qs Js Ts"); tie.dealer = 0
        for (i, hand) in ["2d 3d", "4d 5d", "6d 7d"].enumerated() { tie.players[i].cards = cards(hand); tie.players[i].total = 5; tie.players[i].stack = 0 }
        tie.players[2].folded = true
        tie.settle(now: 0)
        check(tie.players.map(\.stack) == [7, 8, 0], "Split pot with odd chip")

        // A fold wins without showing cards.
        var fold = table(2)
        try fold.start("a", now: 0)
        try fold.act(id(fold), "fold", amount: 0, version: fold.version, now: 0)
        check(fold.phase == "showdown" && chips(fold) == 4000 && fold.snapshot(for: "a").players[1].cards.isEmpty, "Fold win keeps cards hidden")

        // Nobody can raise into opponents who are all-in.
        var covered = table(2)
        covered.players[0].stack = 100
        try covered.start("a", now: 0)
        try covered.act("a", "raise", amount: 100, version: covered.version, now: 0)
        check(!covered.snapshot(for: "1").canRaise, "No raise into an all-in")
        try covered.act("1", "call", amount: 0, version: covered.version, now: 0)
        check(covered.phase == "showdown", "Call of an all-in runs out the board")

        // The log tells an opening bet from a raise, and a call shows the chips paid now.
        var log = table()
        try log.start("a", now: 0)
        try log.act("a", "call", amount: 0, version: log.version, now: 0)
        try log.act("1", "call", amount: 0, version: log.version, now: 0)
        check(log.log.last?.amount == 10, "Call logs chips paid now")
        while log.phase == "preflop" { let p = log.players[log.actor]; try log.act(p.id, p.bet < log.currentBet ? "call" : "check", amount: 0, version: log.version, now: 0) }
        try log.act(id(log), "raise", amount: 20, version: log.version, now: 0)
        try log.act(id(log), "raise", amount: 40, version: log.version, now: 0)
        check(log.log.suffix(2).map(\.action) == ["bet", "raise"], "Opening bet versus raise")

        // Each player sees their own hand category from the flop onwards.
        var category = table(2)
        try category.start("a", now: 0)
        check(category.snapshot(for: "a").handCategory == -1, "No category before the flop")
        category.players[0].cards = cards("As Ad"); category.players[1].cards = cards("7c 2d"); category.board = cards("Ac 9h 4s")
        check(category.snapshot(for: "a").handCategory == 3 && category.snapshot(for: "1").handCategory == 0, "Own hand category")

        // Computer opponents.
        func view(_ hole: [PlayingCard], board: [PlayingCard] = [], currentBet: Int = 20, pot: Int = 60, canRaise: Bool = true, stack: Int = 1000) -> PokerTable {
            PokerTable(phase: "flop", board: board, dealer: 0, actor: 0, currentBet: currentBet, minRaise: 20, hand: 1, version: 1, winners: [], refunds: [], log: [],
                       deadline: 0, pot: pot, canRaise: canRaise, handCategory: -1, runoutFrom: 5, players: [Seat(id: "bot", name: "Bot", stack: stack, bet: 0, folded: false, bot: true, cards: hole)])
        }
        let low = { 0.2 }
        let aces = cards("As Ah"), weak = cards("2s 7h")
        let premium = Bot.choose(view: view(aces), id: "bot", random: low)
        check(premium.action == "raise" && premium.amount >= 40, "Premium hands raise")
        check(Bot.choose(view: view(weak, currentBet: 600, pot: 600), id: "bot", random: low).action == "fold", "Weak hands fold expensive calls")
        check(Bot.choose(view: view(weak, currentBet: 0), id: "bot", random: low).action == "check", "Weak hands never fold a free check")
        check(Bot.choose(view: view(weak, board: cards("2h 2d 7d"), currentBet: 0), id: "bot", random: low).action == "raise", "Strong boards are played")
        check(Bot.choose(view: view(weak, board: cards("Th Jd Ad"), currentBet: 0), id: "bot", random: low).action == "check", "Missed boards are checked")
        check(Bot.choose(view: view(aces, canRaise: false), id: "bot", random: low).action == "call", "Closed betting is respected")
        let shortStack = Bot.choose(view: view(aces, stack: 30), id: "bot", random: low)
        check(shortStack.action == "raise" && shortStack.amount == 30, "Short stacks raise all-in")
        check(Bot.choose(view: view(weak, board: cards("Ts Js Qs Ks As"), currentBet: 900, pot: 1000, canRaise: false), id: "bot", random: low).action == "call", "A shared royal flush is never folded")
        check(Bot.choose(view: view(weak, board: cards("Qs Qh Qd"), currentBet: 0), id: "bot", random: low).action == "check", "Shared trips are not overvalued")
        // The strategy sees only its own cards.
        var secret = table(2)
        try secret.start("a", now: 0)
        let first = Bot.choose(view: secret.snapshot(for: "1"), id: "1", random: low)
        secret.players[0].cards = cards("As Ah"); secret.shoe.reverse()
        let second = Bot.choose(view: secret.snapshot(for: "1"), id: "1", random: low)
        check(first.action == second.action && first.amount == second.amount, "Strategy ignores hidden cards")

        // Many complete hands between computer players keep every chip.
        for opponents in 1...5 {
            var room = Room(host: "you", name: "You", bots: Array(["A", "B", "C", "D", "E"].prefix(opponents)))
            room.players[0].bot = true // Let the computer play the person's seat too.
            for _ in 0..<300 {
                if room.players.filter({ $0.stack > 0 }).count < 2 { for i in room.players.indices { room.players[i].stack = 2000 } }
                try room.start("you", now: 0)
                let total = chips(room)
                var moves = 0
                while !room.betweenHands {
                    _ = try room.tick(now: .infinity); moves += 1
                    check(moves < 500, "Hand finishes")
                    check(chips(room) == total, "Chips are conserved during a hand")
                }
                check(chips(room) == total, "Chips are conserved after the showdown")
                check(room.phase == "showdown" && !room.winners.isEmpty, "Settled hand has a winner")
            }
        }
        // A faster pace lets a computer player move before the engine's deadline.
        var paced = Room(host: "you", name: "You", bots: ["A"])
        try paced.start("you", now: 100)
        if paced.players[paced.actor].bot {
            let waited = try paced.tick(now: 100.5)
            check(!waited, "Bot waits for its thinking time")
            let moved = try paced.tick(now: 100.7, early: 0.9)
            check(moved, "Fast pace moves early")
        }

        // Rebuy only when broke and between hands.
        var broke = table(2)
        broke.players[0].stack = 0
        try broke.rebuy("a")
        check(broke.players[0].stack == 2000, "Rebuy restores 2,000 chips")
        rejects("chips_remaining", "Rebuy with chips left") { try broke.rebuy("a") }

        // Raise shortcuts.
        let live = three.snapshot(for: "a")
        let me = live.players[0]
        check(live.suggestedRaise(for: me, fraction: 0) == min(me.bet + me.stack, live.currentBet + live.minRaise), "Quick raise respects the minimum")
        let tiny = Seat(id: "short", name: "Short", stack: 30, bet: 0, folded: false, bot: false, cards: [])
        check(live.suggestedRaise(for: tiny, fraction: 1) == 30, "Quick raise is capped at the stack")

        // Winning chances.
        check(Equity.estimate(hole: cards("As Ah"), board: [], opponents: 0) == 1, "No opponents: always wins")
        let acesOdds = Equity.estimate(hole: cards("As Ah"), board: [], opponents: 1, iterations: 4000)
        check(acesOdds > 0.80 && acesOdds < 0.89, "Aces win about 85% heads-up (\(acesOdds))")
        let junkOdds = Equity.estimate(hole: cards("7c 2d"), board: [], opponents: 1, iterations: 4000)
        check(junkOdds > 0.28 && junkOdds < 0.40, "Seven-deuce wins about 35% heads-up (\(junkOdds))")
        check(Equity.estimate(hole: cards("As Ks"), board: cards("Qs Js Ts 2d 3c"), opponents: 3, iterations: 300) == 1, "A royal flush always wins")
        let split = Equity.estimate(hole: cards("2c 3d"), board: cards("As Ks Qs Js Ts"), opponents: 1, iterations: 300)
        check(abs(split - 0.5) < 0.0001, "A board royal flush splits")

        // Stats count each hand once, at the showdown.
        var stats = PlayerStats()
        var played = Room(host: "you", name: "You", bots: ["A"])
        played.players[1].bot = false; played.players[1].id = "b"
        try played.start("you", now: 0)
        let before = played
        try played.act(id(played), "fold", amount: 0, version: played.version, now: 0)
        stats.record(before: before, after: played, player: "you")
        stats.record(before: played, after: played, player: "you")
        check(stats.handsPlayed == 1, "A hand is counted once")
        check(stats.handsWon == (played.winners.contains { $0.id == "you" } ? 1 : 0), "Wins are counted")
        let restoredStats = try JSONDecoder().decode(PlayerStats.self, from: JSONEncoder().encode(stats))
        check(restoredStats == stats, "Stats restore")

        // A saved table restores, including one saved before this version's fields were removed.
        let restored = try JSONDecoder().decode(Room.self, from: JSONEncoder().encode(three))
        check(restored.version == three.version && restored.players.map(\.cards) == three.players.map(\.cards), "Saved table restores")
        var legacy = try JSONSerialization.jsonObject(with: JSONEncoder().encode(three)) as! [String: Any]
        legacy["code"] = "TREINO"; legacy["practice"] = true; legacy["runoutFrom"] = nil
        check((try? JSONDecoder().decode(Room.self, from: JSONSerialization.data(withJSONObject: legacy))) != nil, "Older saved tables still open")

        check(PlayingCard(rank: 14, suit: 1).spokenName(language: "pt") == "Ás de copas", "Portuguese card accessibility")
        check(PlayingCard(rank: 12, suit: 3).spokenName(language: "en") == "Queen of clubs", "English card accessibility")
        print("Native checks passed: \(checks)")
    }
}
