import Foundation

/// Duelo de Mãos: Texas Hold'em cards without any betting.
///
/// Each round every player gets two private cards and five community cards are revealed in three
/// stages (flop, turn, river). After each stage a market of face-up cards opens and the players, in
/// turn, may swap one of their private cards for a market card, or keep their own. A card taken by
/// one player is gone for the others. At the end of the round each player scores points for the
/// best five-card hand they hold, and the best hand of the round earns a bonus.
struct DuelPlayer: Identifiable, Equatable {
    let id: Int
    let name: String
    let human: Bool
    var hole: [PlayingCard] = []
    var score = 0
}

struct RoundResult: Equatable {
    let player: Int
    let hand: HandValue
    let points: Int
    let bonus: Int
    var total: Int { points + bonus }
    static func == (a: Self, b: Self) -> Bool { a.player == b.player && a.points == b.points && a.bonus == b.bonus && a.hand.category == b.hand.category }
}

struct PickEvent: Equatable {
    let player: Int
    let taken: PlayingCard?
    let discarded: PlayingCard?
}

enum DuelStage: Equatable { case drafting, roundOver, gameOver }

struct DuelGame {
    static let rounds = 5
    static let winBonus = 5
    static let stageNames = ["flop", "turn", "river"]

    private(set) var players: [DuelPlayer]
    private(set) var round = 1
    /// 0 flop, 1 turn, 2 river.
    private(set) var stage = 0
    private(set) var board: [PlayingCard] = []
    private(set) var market: [PlayingCard] = []
    private(set) var order: [Int] = []
    private(set) var turn = 0
    private(set) var state: DuelStage = .drafting
    private(set) var results: [RoundResult] = []
    private(set) var picks: [PickEvent] = []
    private var deck: [PlayingCard] = []

    init<G: RandomNumberGenerator>(names: [String], using rng: inout G) {
        precondition((2...6).contains(names.count + 1), "2 to 6 players")
        players = [DuelPlayer(id: 0, name: "", human: true)] + names.enumerated().map { DuelPlayer(id: $0.offset + 1, name: $0.element, human: false) }
        deal(using: &rng)
    }

    var current: Int? { state == .drafting && turn < order.count ? order[turn] : nil }
    var humanTurn: Bool { current.map { players[$0].human } ?? false }
    var human: DuelPlayer { players[0] }
    /// Cards still to be revealed on the board this round.
    var hiddenBoard: Int { 5 - board.count }

    func hand(of player: Int, hole: [PlayingCard]? = nil) -> HandValue {
        HandEvaluator.best((hole ?? players[player].hole) + board)
    }

    /// The current player's move: take `market[marketIndex]` in place of `hole[replacing]`, or pass with nil.
    mutating func pick(marketIndex: Int?, replacing holeIndex: Int = 0) {
        guard let player = current else { return }
        if let index = marketIndex {
            guard market.indices.contains(index), players[player].hole.indices.contains(holeIndex) else { return }
            let taken = market.remove(at: index)
            let discarded = players[player].hole[holeIndex]
            players[player].hole[holeIndex] = taken
            picks.append(PickEvent(player: player, taken: taken, discarded: discarded))
        } else {
            picks.append(PickEvent(player: player, taken: nil, discarded: nil))
        }
        turn += 1
        if turn == order.count { closeMarket() }
    }

    mutating func nextRound<G: RandomNumberGenerator>(using rng: inout G) {
        guard state == .roundOver else { return }
        round += 1
        deal(using: &rng)
    }

    /// Players ordered by total score, best first. Ties keep seating order.
    var standings: [DuelPlayer] { players.enumerated().sorted { $0.element.score != $1.element.score ? $0.element.score > $1.element.score : $0.offset < $1.offset }.map(\.element) }
    var winners: [Int] { let top = players.map(\.score).max() ?? 0; return players.filter { $0.score == top }.map(\.id) }

    private mutating func deal<G: RandomNumberGenerator>(using rng: inout G) {
        deck = PlayingCard.deck.shuffled(using: &rng)
        for index in players.indices { players[index].hole = [draw(), draw()] }
        board = [draw(), draw(), draw()]
        stage = 0
        results = []
        picks = []
        state = .drafting
        openMarket()
    }

    private mutating func draw() -> PlayingCard { deck.removeLast() }

    private mutating func openMarket() {
        market = (0...players.count).map { _ in draw() }
        // Whoever chooses first rotates every stage and every round, so nobody always gets first pick.
        let first = (round - 1 + stage) % players.count
        order = players.indices.map { ($0 + first) % players.count }
        turn = 0
    }

    private mutating func closeMarket() {
        market = []
        if stage < 2 {
            stage += 1
            board.append(draw())
            openMarket()
        } else {
            settle()
        }
    }

    private mutating func settle() {
        let hands = players.indices.map { hand(of: $0) }
        let best = hands.max()!
        results = players.indices.map { index in
            RoundResult(player: index, hand: hands[index], points: hands[index].category.points, bonus: hands[index] == best ? Self.winBonus : 0)
        }
        for result in results { players[result.player].score += result.total }
        state = round == Self.rounds ? .gameOver : .roundOver
    }
}

/// How the computer players choose.
enum DuelBot {
    /// Value of a private pair of cards against the visible board, counting draws while cards are still to come.
    static func estimate(hole: [PlayingCard], board: [PlayingCard], cardsToCome: Int) -> Double {
        let cards = hole + board
        let made = HandEvaluator.best(cards)
        var value = made.strength
        guard cardsToCome > 0, made.category < .straight else { return value }
        // Flush draw: four of one suit, at least one of them private.
        for suit in 0..<4 where cards.filter({ $0.suit == suit }).count == 4 && hole.contains(where: { $0.suit == suit }) {
            value += cardsToCome == 2 ? 0.55 : 0.35
        }
        // Straight draw: four ranks inside a five-rank window, using a private card.
        let ranks = Set(cards.flatMap { $0.rank == 14 ? [14, 1] : [$0.rank] })
        let privateRanks = Set(hole.flatMap { $0.rank == 14 ? [14, 1] : [$0.rank] })
        if (1...10).contains(where: { low in
            let window = Set(low...low + 4)
            return window.intersection(ranks).count == 4 && !window.intersection(privateRanks).isEmpty
        }) { value += cardsToCome == 2 ? 0.4 : 0.25 }
        return value
    }

    /// Returns the market card to take and which private card it replaces, or nil to keep the current cards.
    static func choose<G: RandomNumberGenerator>(in game: DuelGame, using rng: inout G) -> (market: Int, replacing: Int)? {
        guard let player = game.current else { return nil }
        let hole = game.players[player].hole
        let toCome = game.hiddenBoard
        let keep = estimate(hole: hole, board: game.board, cardsToCome: toCome)
        var best: (market: Int, replacing: Int)?
        var bestValue = keep + 0.02
        for (m, card) in game.market.enumerated() {
            for slot in hole.indices {
                var candidate = hole
                candidate[slot] = card
                // A little noise keeps the opponents from playing identically every time.
                let value = estimate(hole: candidate, board: game.board, cardsToCome: toCome) + Double.random(in: 0...0.03, using: &rng)
                if value > bestValue { bestValue = value; best = (m, slot) }
            }
        }
        return best
    }
}
