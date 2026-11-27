import Foundation
import SwiftUI

@MainActor final class Preferences: ObservableObject {
    @Published var language: String { didSet { UserDefaults.standard.set(language, forKey: "language") } }
    @Published var appearance: String { didSet { UserDefaults.standard.set(appearance, forKey: "appearance") } }
    @Published var opponents: Int { didSet { UserDefaults.standard.set(opponents, forKey: "opponents") } }
    init() {
        language = UserDefaults.standard.string(forKey: "language") ?? (Locale.preferredLanguages.first?.hasPrefix("pt") == false ? "en" : "pt")
        appearance = UserDefaults.standard.string(forKey: "appearance") ?? "system"
        let saved = UserDefaults.standard.integer(forKey: "opponents")
        opponents = (1...5).contains(saved) ? saved : 3
    }
    var scheme: ColorScheme? { appearance == "dark" ? .dark : appearance == "light" ? .light : nil }
    func text(_ pt: String, _ en: String) -> String { language == "pt" ? pt : en }
    func category(_ value: HandCategory) -> String {
        let pt = ["Carta alta", "Par", "Dois pares", "Trio", "Sequência", "Cor", "Full house", "Póquer", "Sequência de cor", "Sequência real"]
        let en = ["High card", "Pair", "Two pair", "Three of a kind", "Straight", "Flush", "Full house", "Four of a kind", "Straight flush", "Royal flush"]
        return (language == "pt" ? pt : en)[value.rawValue]
    }
    func stage(_ index: Int) -> String {
        [text("Flop", "Flop"), text("Turn", "Turn"), text("River", "River")][min(max(index, 0), 2)]
    }
    func playerName(_ player: DuelPlayer) -> String { player.human ? text("Tu", "You") : player.name }
}

/// Personal records kept on this device only.
@MainActor final class Records: ObservableObject {
    @Published private(set) var played: Int
    @Published private(set) var won: Int
    @Published private(set) var bestScore: Int
    @Published private(set) var bestHand: Int
    private let defaults = UserDefaults.standard
    init() {
        played = defaults.integer(forKey: "played")
        won = defaults.integer(forKey: "won")
        bestScore = defaults.integer(forKey: "bestScore")
        bestHand = defaults.object(forKey: "bestHand") == nil ? -1 : defaults.integer(forKey: "bestHand")
    }
    func record(score: Int, won didWin: Bool, bestHand hand: HandCategory) {
        played += 1
        if didWin { won += 1 }
        bestScore = max(bestScore, score)
        bestHand = max(bestHand, hand.rawValue)
        defaults.set(played, forKey: "played"); defaults.set(won, forKey: "won")
        defaults.set(bestScore, forKey: "bestScore"); defaults.set(bestHand, forKey: "bestHand")
    }
    func reset() {
        played = 0; won = 0; bestScore = 0; bestHand = -1
        for key in ["played", "won", "bestScore", "bestHand"] { defaults.removeObject(forKey: key) }
    }
}
