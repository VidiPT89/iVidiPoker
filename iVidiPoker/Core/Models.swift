import Foundation
import SwiftUI

struct PlayingCard: Codable, Hashable {
    let rank: Int
    let suit: Int
    var symbol: String { ["♠", "♥", "♦", "♣"][min(max(suit, 0), 3)] }
    var label: String { [11:"J",12:"Q",13:"K",14:"A"][rank] ?? String(rank) }
    var red: Bool { suit == 1 || suit == 2 }
    func spokenName(language:String) -> String {
        let portuguese=language=="pt"
        let ranks=portuguese ? [11:"Valete",12:"Dama",13:"Rei",14:"Ás"] : [11:"Jack",12:"Queen",13:"King",14:"Ace"]
        let suits=portuguese ? ["espadas","copas","ouros","paus"] : ["spades","hearts","diamonds","clubs"]
        return (ranks[rank] ?? String(rank))+(portuguese ? " de ":" of ")+suits[min(max(suit,0),3)]
    }
}
struct Seat: Codable, Identifiable {
    let id: String
    let name: String
    let stack: Int
    let bet: Int
    let folded: Bool
    let bot: Bool
    let cards: [PlayingCard]
}
struct Refund: Codable { let id: String; let amount: Int }
struct Winner: Codable { let id: String; let amount: Int; let category: Int }
struct TableEvent: Codable { let name: String; let action: String; let amount: Int }
struct PokerTable: Codable {
    let phase: String
    let board: [PlayingCard]
    let dealer: Int
    let actor: Int
    let currentBet: Int
    let minRaise: Int
    let hand: Int
    let version: Int
    let winners: [Winner]
    let refunds: [Refund]
    let log: [TableEvent]
    let deadline: Double
    let pot: Int
    let canRaise: Bool
    /// Category of your own best hand once the flop is out, otherwise -1.
    let handCategory: Int
    /// Board size when the rest of the board was dealt at once because everyone was all-in; 5 when it was not.
    let runoutFrom: Int
    let players: [Seat]
    var betweenHands: Bool { phase == "waiting" || phase == "showdown" }
    func suggestedRaise(for player: Seat, fraction: Double) -> Int {
        let maximum=player.bet+player.stack
        let call=max(0,currentBet-player.bet)
        let increment=max(minRaise,Int((Double(pot+call)*fraction).rounded()))
        return min(maximum,currentBet+increment)
    }
}
@MainActor final class Preferences: ObservableObject {
    @Published var language: String { didSet { UserDefaults.standard.set(language, forKey: "language") } }
    @Published var appearance: String { didSet { UserDefaults.standard.set(appearance, forKey: "appearance") } }
    init() {
        language = UserDefaults.standard.string(forKey: "language") ?? "pt"
        appearance = UserDefaults.standard.string(forKey: "appearance") ?? "system"
    }
    var scheme: ColorScheme? { appearance == "dark" ? .dark : appearance == "light" ? .light : nil }
    func text(_ pt: String, _ en: String) -> String { language == "pt" ? pt : en }
    func phase(_ value: String) -> String {
        switch value {
        case "waiting": return text("À espera de jogadores", "Waiting for players")
        case "preflop": return text("Pré-flop", "Preflop")
        case "showdown": return text("Resultado da mão", "Hand result")
        default: return value.capitalized
        }
    }
    func action(_ value: String) -> String {
        switch value {
        case "fold": return text("Desistiu", "Folded")
        case "check": return text("Passou", "Checked")
        case "call": return text("Pagou", "Called")
        case "bet": return text("Apostou", "Bet")
        default: return text("Aumentou", "Raised")
        }
    }
    func category(_ value: Int) -> String {
        let pt = ["Carta alta", "Par", "Dois pares", "Trio", "Sequência", "Cor", "Full house", "Poker", "Sequência de cor"]
        let en = ["High card", "Pair", "Two pair", "Three of a kind", "Straight", "Flush", "Full house", "Four of a kind", "Straight flush"]
        return value < 0 ? text("Todos desistiram", "Everyone folded") : (language == "pt" ? pt : en)[min(value,8)]
    }
    func error(_ code: String) -> String {
        switch code {
        case "stale_state": return text("A mesa mudou. Confirma a jogada e tenta novamente.", "The table changed. Check your action and try again.")
        case "need_players": return text("São necessários pelo menos dois jogadores com fichas.", "At least two players with chips are needed.")
        case "finish_hand_first", "hand_in_progress": return text("Termina esta mão primeiro.", "Finish this hand first.")
        case "raise_too_small", "invalid_raise": return text("Escolhe um aumento válido ou aposta todas as fichas.", "Choose a valid raise or go all-in.")
        case "not_your_turn": return text("Aguarda pela tua vez.", "Wait for your turn.")
        default: return text("Essa jogada não é possível agora.", "That move is not possible right now.")
        }
    }
}
