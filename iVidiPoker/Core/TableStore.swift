import Foundation

/// Runs the practice table on this device and keeps it between launches.
@MainActor final class TableStore: ObservableObject {
    static let playerID = "you"
    static let botNames = ["Aurora", "Duarte", "Leonor", "Tomás", "Inês"]
    private static let storageKey = "practiceTable"
    @Published private(set) var table: PokerTable?
    @Published var error: String?
    // The views share these with the earlier online client; nothing here waits on a network.
    let busy = false
    let disconnected = false
    private var room: Room? {
        didSet { table = room?.snapshot(for: Self.playerID); save() }
    }
    init() {
        if let data = UserDefaults.standard.data(forKey: Self.storageKey), let saved = try? JSONDecoder().decode(Room.self, from: data) {
            room = saved
            table = saved.snapshot(for: Self.playerID)
        }
    }
    private func save() {
        if let room, let data = try? JSONEncoder().encode(room) { UserDefaults.standard.set(data, forKey: Self.storageKey) }
        else { UserDefaults.standard.removeObject(forKey: Self.storageKey) }
    }
    /// Applies a change to a copy, so a rejected move leaves the table as it was.
    private func mutate(_ change: (inout Room) throws -> Void) {
        guard var copy = room else { return }
        do { try change(&copy); room = copy; error = nil }
        catch { self.error = (error as? GameError)?.code ?? "invalid_action" }
    }
    func create(opponents: Int, name: String) async {
        let count = min(max(opponents, 1), Self.botNames.count)
        room = Room(host: Self.playerID, name: name, bots: Array(Self.botNames.prefix(count)))
    }
    func command(_ name: String, body: [String: Any] = [:]) async {
        switch name {
        case "start": mutate { try $0.start(Self.playerID) }
        case "rebuy": mutate { try $0.rebuy(Self.playerID) }
        case "leave":
            guard room?.betweenHands == true else { error = "finish_hand_first"; return }
            room = nil
        default: break
        }
    }
    func action(_ action: String, amount: Int = 0) async {
        guard let version = room?.version else { return }
        mutate { try $0.act(Self.playerID, action, amount: amount, version: version) }
    }
    /// Lets the computer players move when their short thinking time is over.
    func run() async {
        while !Task.isCancelled {
            if let room, room.due(now: Date().timeIntervalSince1970) { mutate { _ = try $0.tick() } }
            do { try await Task.sleep(for: .milliseconds(250)) } catch { return }
        }
    }
}
