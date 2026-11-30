import Foundation

/// The Texas Hold'em rules, running on the device.
struct GameError: Error, Equatable { let code: String }
private func demand(_ condition: Bool, _ code: String) throws { if !condition { throw GameError(code: code) } }

enum HandRank {
    /// Lexicographic ranking encoded in base 15, including every relevant kicker.
    static func five(_ cards: [PlayingCard]) -> Int {
        let ranks = cards.map(\.rank).sorted(by: >)
        var unique: [Int] = []
        for rank in ranks where !unique.contains(rank) { unique.append(rank) }
        let groups = unique.map { rank in (rank, ranks.filter { $0 == rank }.count) }
            .sorted { $0.1 != $1.1 ? $0.1 > $1.1 : $0.0 > $1.0 }
        let flush = cards.allSatisfy { $0.suit == cards[0].suit }
        let straight = unique.count == 5 ? (unique[0] - unique[4] == 4 ? unique[0] : unique == [14, 5, 4, 3, 2] ? 5 : 0) : 0
        var value: [Int]
        if flush && straight > 0 { value = [8, straight] }
        else if groups[0].1 == 4 { value = [7, groups[0].0, groups[1].0] }
        else if groups[0].1 == 3 && groups[1].1 == 2 { value = [6, groups[0].0, groups[1].0] }
        else if flush { value = [5] + ranks }
        else if straight > 0 { value = [4, straight] }
        else if groups[0].1 == 3 { value = [3] + groups.map(\.0) }
        else if groups[0].1 == 2 && groups[1].1 == 2 { value = [2] + groups.map(\.0) }
        else if groups[0].1 == 2 { value = [1] + groups.map(\.0) }
        else { value = [0] + ranks }
        while value.count < 6 { value.append(0) }
        return value.reduce(0) { $0 * 15 + $1 }
    }
    /// Best five-card value among five to seven cards.
    static func best(_ cards: [PlayingCard]) -> Int {
        precondition(cards.count >= 5 && cards.count <= 7, "invalid_cards")
        let n = cards.count
        var best = 0
        for a in 0..<(n - 4) { for b in (a + 1)..<(n - 3) { for c in (b + 1)..<(n - 2) { for d in (c + 1)..<(n - 1) { for e in (d + 1)..<n {
            best = max(best, five([cards[a], cards[b], cards[c], cards[d], cards[e]]))
        } } } } }
        return best
    }
    static func category(_ value: Int) -> Int { value / 759_375 } // 15^5
}

struct RoomPlayer: Codable {
    var id: String
    var name: String
    var bot: Bool
    var stack = 2000
    var cards: [PlayingCard] = []
    var bet = 0
    var total = 0
    var folded = false
    var actedAt: Int? = nil
}

struct Room: Codable {
    static let botDelay = 1.5
    var host: String
    var players: [RoomPlayer]
    var phase = "waiting"
    var board: [PlayingCard] = []
    var shoe: [PlayingCard] = []
    var dealer = -1
    var actor = -1
    var currentBet = 0
    var minRaise = 20
    var hand = 0
    var version = 0
    var winners: [Winner] = []
    var refunds: [Refund] = []
    var showdownRevealed = false
    var log: [TableEvent] = []
    /// Seconds since 1970 when the computer player on turn answers; 0 while a person is on turn.
    var deadline: Double = 0
    /// Board size when everyone was all-in and the rest of the board was dealt at once; nil otherwise. Optional so older saves still open.
    var runoutFrom: Int? = nil

    init(host: String, name: String, bots: [String]) {
        self.host = host
        players = [RoomPlayer(id: host, name: name, bot: false)] + bots.enumerated().map { RoomPlayer(id: "bot-\($0.offset)", name: $0.element, bot: true) }
    }
    var betweenHands: Bool { phase == "waiting" || phase == "showdown" }

    static func deck() -> [PlayingCard] {
        var cards = (0..<52).map { PlayingCard(rank: $0 % 13 + 2, suit: $0 / 13) }
        var generator = SystemRandomNumberGenerator()
        cards.shuffle(using: &generator)
        return cards
    }
    private func active() -> [RoomPlayer] { players.filter { !$0.folded } }
    private func canAct(_ p: RoomPlayer) -> Bool { !p.folded && p.stack > 0 }
    private func bettingReopened(_ p: RoomPlayer) -> Bool { p.actedAt == nil || currentBet - p.actedAt! >= minRaise }
    private func needsAction(_ p: RoomPlayer) -> Bool { canAct(p) && (p.actedAt == nil || p.bet < currentBet) }
    private func next(_ from: Int, _ predicate: (RoomPlayer) -> Bool) -> Int {
        let n = players.count
        for offset in 1...n { let i = (from + offset + n) % n; if predicate(players[i]) { return i } }
        return -1
    }
    private mutating func pay(_ i: Int, _ amount: Int) {
        let paid = min(amount, players[i].stack)
        players[i].stack -= paid; players[i].bet += paid; players[i].total += paid
    }
    private mutating func setActor(_ i: Int, now: Double) {
        actor = i
        deadline = i >= 0 && players[i].bot ? now + Room.botDelay : 0
    }

    mutating func start(_ id: String, now: Double = Date().timeIntervalSince1970) throws {
        try demand(host == id, "host_only")
        try demand(betweenHands, "hand_in_progress")
        // Computer players who ran out of chips sit back down with a fresh stack.
        for i in players.indices where players[i].bot && players[i].stack == 0 { players[i].stack = 2000 }
        try demand(players.filter { $0.stack > 0 }.count >= 2, "need_players")
        shoe = Room.deck(); board = []; winners = []; refunds = []; showdownRevealed = false; runoutFrom = nil; log = []; hand += 1; version += 1
        currentBet = 20; minRaise = 20; phase = "preflop"
        for i in players.indices { players[i].cards = []; players[i].bet = 0; players[i].total = 0; players[i].folded = players[i].stack == 0; players[i].actedAt = nil }
        dealer = next(dealer) { !$0.folded }
        for _ in 0..<2 { for i in players.indices where !players[i].folded { players[i].cards.append(shoe.removeLast()) } }
        let headsUp = active().count == 2
        let small = headsUp ? dealer : next(dealer) { !$0.folded }
        let big = next(small) { !$0.folded }
        pay(small, 10); pay(big, 20)
        let first = next(big) { needsAction($0) }
        setActor(first, now: now)
        advance(now: now)
    }
    private mutating func reveal() {
        _ = shoe.removeLast() // Burn a card before every community street.
        let count = board.isEmpty ? 3 : 1
        for _ in 0..<count { board.append(shoe.removeLast()) }
    }
    mutating func settle(now: Double) {
        let remaining = active()
        var winnings: [String: Int] = [:]
        var returned: [String: Int] = [:]
        showdownRevealed = remaining.count > 1
        let levels = Array(Set(players.map(\.total).filter { $0 > 0 })).sorted()
        var previous = 0
        for level in levels {
            let contributors = players.filter { $0.total >= level }
            let amount = (level - previous) * contributors.count; previous = level
            if contributors.count == 1 { returned[contributors[0].id, default: 0] += amount; continue }
            let candidates = contributors.filter { !$0.folded }
            guard !candidates.isEmpty else { continue }
            let scores = candidates.map { p in (p, remaining.count == 1 || candidates.count == 1 ? 0 : HandRank.best(p.cards + board)) }
            let top = scores.map(\.1).max() ?? 0
            let ids = players.map(\.id), button = dealer
            let seat: (RoomPlayer) -> Int = { p in
                let index = ids.firstIndex(of: p.id) ?? 0
                return (index - button - 1 + ids.count * 2) % ids.count
            }
            let winners = scores.filter { $0.1 == top }.map(\.0).sorted { seat($0) < seat($1) }
            for (i, p) in winners.enumerated() { winnings[p.id, default: 0] += amount / winners.count + (i < amount % winners.count ? 1 : 0) }
        }
        winners = players.compactMap { p in
            guard let amount = winnings[p.id] else { return nil }
            return Winner(id: p.id, amount: amount, category: remaining.count > 1 ? HandRank.category(HandRank.best(p.cards + board)) : -1)
        }
        refunds = players.compactMap { p in returned[p.id].map { Refund(id: p.id, amount: $0) } }
        for i in players.indices { players[i].stack += (winnings[players[i].id] ?? 0) + (returned[players[i].id] ?? 0) }
        phase = "showdown"; setActor(-1, now: now)
    }
    private mutating func advance(now: Double) {
        if active().count == 1 { settle(now: now); return }
        let able = players.filter(canAct)
        // A sole non-all-in player only acts if there is an outstanding call.
        if able.count <= 1 && able.allSatisfy({ $0.bet >= currentBet }) {
            if board.count < 5 { runoutFrom = board.count }
            while board.count < 5 { reveal() }
            settle(now: now); return
        }
        if players.contains(where: needsAction) {
            if actor < 0 || !needsAction(players[actor]) { setActor(next(actor) { needsAction($0) }, now: now) }
            return
        }
        if phase == "river" { settle(now: now); return }
        reveal(); phase = board.count == 3 ? "flop" : board.count == 4 ? "turn" : "river"
        currentBet = 0; minRaise = 20
        for i in players.indices { players[i].bet = 0; players[i].actedAt = nil }
        setActor(next(dealer) { needsAction($0) }, now: now)
        advance(now: now)
    }
    /// Applies a move. On error the room is left unchanged, because the caller works on a copy.
    mutating func act(_ id: String, _ action: String, amount: Int, version expected: Int, now: Double = Date().timeIntervalSince1970) throws {
        try demand(expected == version, "stale_state")
        try demand(actor >= 0 && players[actor].id == id, "not_your_turn")
        let i = actor
        let call = currentBet - players[i].bet
        let openingBet = currentBet == 0
        let previousBet = players[i].bet
        switch action {
        case "fold": players[i].folded = true
        case "check": try demand(call == 0, "must_call")
        case "call": try demand(call > 0, "nothing_to_call"); pay(i, call)
        case "raise":
            try demand(players.contains { $0.id != id && canAct($0) }, "no_raise_opponent")
            try demand(amount > currentBet && amount <= players[i].bet + players[i].stack, "invalid_raise")
            try demand(bettingReopened(players[i]), "raise_not_reopened")
            let increment = amount - currentBet
            try demand(increment >= minRaise || amount == players[i].bet + players[i].stack, "raise_too_small")
            pay(i, amount - players[i].bet); currentBet = amount
            if increment >= minRaise { minRaise = increment }
        default: throw GameError(code: "invalid_action")
        }
        players[i].actedAt = currentBet
        let shown = action == "raise" && openingBet ? "bet" : action
        log.append(TableEvent(name: players[i].name, action: shown, amount: action == "call" ? players[i].bet - previousBet : players[i].bet))
        log = Array(log.suffix(8))
        version += 1
        setActor(next(actor) { needsAction($0) }, now: now)
        advance(now: now)
    }
    mutating func rebuy(_ id: String) throws {
        try demand(betweenHands, "hand_in_progress")
        guard let i = players.firstIndex(where: { $0.id == id }) else { throw GameError(code: "not_at_table") }
        try demand(players[i].stack == 0, "chips_remaining")
        players[i].stack = 2000; version += 1
    }
    func snapshot(for id: String) -> PokerTable {
        let me = players.first { $0.id == id }
        let category = (me?.cards.count == 2 && board.count >= 3) ? HandRank.category(HandRank.best(me!.cards + board)) : -1
        let canRaise = actor >= 0 && players[actor].id == id && me.map { bettingReopened($0) && $0.bet + $0.stack > currentBet } == true
            && players.contains { $0.id != id && canAct($0) }
        return PokerTable(phase: phase, board: board, dealer: dealer, actor: actor,
            currentBet: currentBet, minRaise: minRaise, hand: hand, version: version, winners: winners, refunds: refunds, log: log,
            deadline: deadline * 1000, pot: phase == "showdown" ? 0 : players.reduce(0) { $0 + $1.total }, canRaise: canRaise,
            handCategory: category, runoutFrom: runoutFrom ?? 5,
            players: players.map { p in Seat(id: p.id, name: p.name, stack: p.stack, bet: p.bet, folded: p.folded, bot: p.bot,
                cards: p.id == id || (phase == "showdown" && !p.folded && showdownRevealed) ? p.cards : []) })
    }
    /// True when the computer player on turn should move.
    func due(now: Double) -> Bool { actor >= 0 && players[actor].bot && now >= deadline }
    /// Lets the computer player on turn move. `early` lets a caller with a faster pace move before the deadline.
    mutating func tick(now: Double = Date().timeIntervalSince1970, early: Double = 0, random: () -> Double = { Double.random(in: 0..<1) }) throws -> Bool {
        guard due(now: now + early) else { return false }
        let p = players[actor]
        let decision = Bot.choose(view: snapshot(for: p.id), id: p.id, random: random)
        try act(p.id, decision.action, amount: decision.amount, version: version, now: now)
        return true
    }
}

/// Sees the same private projection as a player, never the deck or another hand.
enum Bot {
    static func choose(view: PokerTable, id: String, random: () -> Double) -> (action: String, amount: Int) {
        guard let player = view.players.first(where: { $0.id == id }), player.cards.count == 2 else { return ("fold", 0) }
        let first = player.cards[0], second = player.cards[1]
        let call = max(0, view.currentBet - player.bet)
        let maximum = player.bet + player.stack
        let pot = max(20, view.pot)
        var strength: Double
        if view.board.count < 3 {
            let high = Double(max(first.rank, second.rank)), low = Double(min(first.rank, second.rank))
            strength = first.rank == second.rank
                ? 0.55 + high / 35
                : 0.12 + high / 42 + low / 65 + (first.suit == second.suit ? 0.07 : 0) + (high - low <= 2 ? 0.05 : 0)
        } else {
            let value = HandRank.best(player.cards + view.board)
            let category = HandRank.category(value)
            strength = [0.16, 0.42, 0.64, 0.76, 0.85, 0.91, 0.96, 0.99, 1][category]
            let highestBoard = view.board.map(\.rank).max() ?? 0
            if category == 1 && player.cards.contains(where: { $0.rank == highestBoard }) { strength += 0.12 }
            let privatePair = first.rank == second.rank || player.cards.contains { hole in view.board.contains { $0.rank == hole.rank } }
            if category >= 1 && category <= 3 && !privatePair { strength = 0.22 + Double(max(first.rank, second.rank)) / 100 }
            // A strong shared board is not, by itself, a strong private advantage.
            if view.board.count == 5 && HandRank.best(view.board) == value {
                let royal = category == 8 && (value / 50_625) % 15 == 14
                strength = royal ? 1 : min(strength, 0.35)
            }
        }
        let roll = random()
        let paid = Double(min(call, player.stack))
        let price = paid / (Double(pot) + paid)
        if call > 0 && strength < 0.65 && (price > strength * 0.65 || Double(call) > Double(player.stack) * 0.4) && roll < 0.85 { return ("fold", 0) }
        let valueRaise = strength >= 0.64 && roll < 0.55
        let bluff = call == 0 && strength < 0.4 && roll < 0.05
        if view.canRaise && (valueRaise || bluff) {
            let increment = max(view.minRaise, Int((Double(pot + call) * (strength > 0.85 ? 0.75 : 0.5)).rounded()))
            return ("raise", min(maximum, view.currentBet + increment))
        }
        return (call == 0 ? "check" : "call", 0)
    }
}

/// Monte Carlo estimate of how often a hand wins against the opponents still in it.
enum Equity {
    /// Share of the pot won on average (0...1), counting split pots as fractions.
    static func estimate(hole: [PlayingCard], board: [PlayingCard], opponents: Int, iterations: Int = 1500) -> Double {
        guard hole.count == 2, board.count <= 5 else { return 0 }
        guard opponents > 0 else { return 1 }
        let known = Set((hole + board).map { $0.rank * 4 + $0.suit })
        let rest = (0..<52).map { PlayingCard(rank: $0 % 13 + 2, suit: $0 / 13) }.filter { !known.contains($0.rank * 4 + $0.suit) }
        var generator = SystemRandomNumberGenerator()
        let needed = opponents * 2 + (5 - board.count)
        var won = 0.0
        for _ in 0..<iterations {
            var deck = rest
            // Only the cards needed are drawn: a partial shuffle of the front of the deck.
            for i in 0..<needed { deck.swapAt(i, Int.random(in: i..<deck.count, using: &generator)) }
            let fullBoard = board + deck[(opponents * 2)..<needed]
            let mine = HandRank.best(hole + fullBoard)
            var ties = 1, beaten = false
            for o in 0..<opponents {
                let theirs = HandRank.best([deck[o * 2], deck[o * 2 + 1]] + fullBoard)
                if theirs > mine { beaten = true; break }
                if theirs == mine { ties += 1 }
            }
            if !beaten { won += 1 / Double(ties) }
        }
        return won / Double(iterations)
    }
}

/// The person's results across hands, kept on the device.
struct PlayerStats: Codable, Equatable {
    var handsPlayed = 0
    var handsWon = 0
    var biggestPot = 0
    var bestCategory = -1
    var winRate: Double { handsPlayed == 0 ? 0 : Double(handsWon) / Double(handsPlayed) }
    /// Counts a hand once, when it reaches the showdown.
    mutating func record(before: Room?, after: Room, player id: String) {
        guard before?.phase != "showdown", after.phase == "showdown",
              let me = after.players.first(where: { $0.id == id }), me.cards.count == 2 else { return }
        handsPlayed += 1
        if let win = after.winners.first(where: { $0.id == id }) {
            handsWon += 1
            biggestPot = max(biggestPot, win.amount)
        }
        if !me.folded && after.board.count >= 3 {
            bestCategory = max(bestCategory, HandRank.category(HandRank.best(me.cards + after.board)))
        }
    }
}
