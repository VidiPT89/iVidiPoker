import Foundation

struct PlayingCard: Codable, Hashable, Identifiable {
    let rank: Int  // 2...14 (14 = ace)
    let suit: Int  // 0 spades, 1 hearts, 2 diamonds, 3 clubs
    var id: Int { rank * 4 + suit }
    var symbol: String { ["♠", "♥", "♦", "♣"][min(max(suit, 0), 3)] }
    var label: String { [11: "J", 12: "Q", 13: "K", 14: "A"][rank] ?? String(rank) }
    var short: String { label + symbol }
    var red: Bool { suit == 1 || suit == 2 }
    func spokenName(language: String) -> String {
        let portuguese = language == "pt"
        let ranks = portuguese ? [11: "Valete", 12: "Dama", 13: "Rei", 14: "Ás"] : [11: "Jack", 12: "Queen", 13: "King", 14: "Ace"]
        let suits = portuguese ? ["espadas", "copas", "ouros", "paus"] : ["spades", "hearts", "diamonds", "clubs"]
        return (ranks[rank] ?? String(rank)) + (portuguese ? " de " : " of ") + suits[min(max(suit, 0), 3)]
    }
    static let deck: [PlayingCard] = (0..<4).flatMap { suit in (2...14).map { PlayingCard(rank: $0, suit: suit) } }
}

/// Hand categories, weakest to strongest. `royalFlush` is scored separately from other straight flushes.
enum HandCategory: Int, Comparable, CaseIterable {
    case highCard, pair, twoPair, trips, straight, flush, fullHouse, quads, straightFlush, royalFlush
    static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }
    /// Points awarded at the end of each round for the hand you finish with.
    var points: Int { [0, 2, 5, 10, 15, 20, 25, 50, 75, 100][rawValue] }
}

struct HandValue: Comparable {
    let category: HandCategory
    /// Ranks that break ties within a category, most significant first.
    let tiebreak: [Int]
    static func < (a: Self, b: Self) -> Bool {
        if a.category != b.category { return a.category < b.category }
        return a.tiebreak.lexicographicallyPrecedes(b.tiebreak)
    }
    /// Strength as a number in [category, category + 1), used by the computer players.
    var strength: Double {
        var fraction = 0.0, scale = 1.0
        for rank in tiebreak.prefix(5) { scale /= 15; fraction += Double(rank) * scale }
        return Double(category.rawValue) + fraction
    }
}

enum HandEvaluator {
    /// Best five-card hand from any number of cards. With fewer than five, straights and flushes are not possible.
    static func best(_ cards: [PlayingCard]) -> HandValue {
        guard cards.count > 5 else { return evaluate(cards) }
        var best: HandValue?
        let n = cards.count
        for a in 0..<n - 4 { for b in a + 1..<n - 3 { for c in b + 1..<n - 2 { for d in c + 1..<n - 1 { for e in d + 1..<n {
            let value = evaluate([cards[a], cards[b], cards[c], cards[d], cards[e]])
            if best == nil || best! < value { best = value }
        }}}}}
        return best!
    }

    static func evaluate(_ cards: [PlayingCard]) -> HandValue {
        var counts: [Int: Int] = [:]
        for card in cards { counts[card.rank, default: 0] += 1 }
        // Groups sorted by size, then rank: e.g. full house 9-9-9-4-4 → [(9,3),(4,2)].
        let groups = counts.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key > $1.key }
        let ordered = groups.map(\.key)
        if cards.count == 5 {
            let flush = Set(cards.map(\.suit)).count == 1
            let ranks = Set(cards.map(\.rank))
            var straightHigh: Int?
            if ranks.count == 5 {
                let sorted = ranks.sorted()
                if sorted.last! - sorted.first! == 4 { straightHigh = sorted.last! }
                else if sorted == [2, 3, 4, 5, 14] { straightHigh = 5 }
            }
            if let high = straightHigh, flush { return HandValue(category: high == 14 ? .royalFlush : .straightFlush, tiebreak: [high]) }
            if groups[0].value == 4 { return HandValue(category: .quads, tiebreak: ordered) }
            if groups[0].value == 3 && groups.count == 2 { return HandValue(category: .fullHouse, tiebreak: ordered) }
            if flush { return HandValue(category: .flush, tiebreak: cards.map(\.rank).sorted(by: >)) }
            if let high = straightHigh { return HandValue(category: .straight, tiebreak: [high]) }
        }
        switch groups.first?.value ?? 0 {
        case 4: return HandValue(category: .quads, tiebreak: ordered)
        case 3: return HandValue(category: groups.count > 1 && groups[1].value >= 2 ? .fullHouse : .trips, tiebreak: ordered)
        case 2: return HandValue(category: groups.count > 1 && groups[1].value == 2 ? .twoPair : .pair, tiebreak: ordered)
        default: return HandValue(category: .highCard, tiebreak: ordered)
        }
    }
}

/// Small deterministic generator so games and tests can be replayed from a seed.
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
