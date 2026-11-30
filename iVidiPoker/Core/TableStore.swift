import Foundation

/// Runs the practice table on this device and keeps it, and the person's results, between launches.
@MainActor final class TableStore: ObservableObject {
    static let playerID = "you"
    static let botNames = ["Aurora", "Duarte", "Leonor", "Tomás", "Inês"]
    /// UserDefaults key for the "fast opponents" setting.
    static let fastOpponentsKey = "fastOpponents"
    /// How long the computer players think, in seconds.
    static func thinkTime(fast: Bool) -> Double { fast ? 0.6 : Room.botDelay }
    private static let tableKey = "practiceTable"
    private static let statsKey = "stats"
    @Published private(set) var table: PokerTable?
    @Published private(set) var stats = PlayerStats()
    @Published var error: String?
    private var room: Room? {
        didSet {
            table = room?.snapshot(for: Self.playerID)
            if let room { stats.record(before: oldValue, after: room, player: Self.playerID) }
            save()
        }
    }
    init() {
        let defaults = UserDefaults.standard
        if let data = defaults.data(forKey: Self.statsKey), let saved = try? JSONDecoder().decode(PlayerStats.self, from: data) { stats = saved }
        if let data = defaults.data(forKey: Self.tableKey), let saved = try? JSONDecoder().decode(Room.self, from: data) {
            room = saved
            table = saved.snapshot(for: Self.playerID)
        }
    }
    private func save() {
        let defaults = UserDefaults.standard
        if let room, let data = try? JSONEncoder().encode(room) { defaults.set(data, forKey: Self.tableKey) }
        else { defaults.removeObject(forKey: Self.tableKey) }
        if let data = try? JSONEncoder().encode(stats) { defaults.set(data, forKey: Self.statsKey) }
    }
    /// Applies a change to a copy, so a rejected move leaves the table as it was.
    private func mutate(_ change: (inout Room) throws -> Void) {
        guard var copy = room else { return }
        do { try change(&copy); room = copy; error = nil }
        catch { self.error = (error as? GameError)?.code ?? "invalid_action" }
    }
    func create(opponents: Int, name: String) {
        let count = min(max(opponents, 1), Self.botNames.count)
        room = Room(host: Self.playerID, name: name, bots: Array(Self.botNames.prefix(count)))
    }
    func start() { mutate { try $0.start(Self.playerID) } }
    func rebuy() { mutate { try $0.rebuy(Self.playerID) } }
    func leave() {
        guard room?.betweenHands == true else { error = "finish_hand_first"; return }
        room = nil
    }
    func action(_ action: String, amount: Int = 0) {
        guard let version = room?.version else { return }
        mutate { try $0.act(Self.playerID, action, amount: amount, version: version) }
    }
    func resetStats() { stats = PlayerStats(); save() }
    /// Lets the computer players move when their thinking time is over.
    func run() async {
        while !Task.isCancelled {
            let fast = UserDefaults.standard.bool(forKey: Self.fastOpponentsKey)
            // The engine schedules bots 1.5 s ahead; the fast pace answers earlier.
            let ahead = Room.botDelay - Self.thinkTime(fast: fast)
            if let room, room.due(now: Date().timeIntervalSince1970 + ahead) { mutate { _ = try $0.tick(early: ahead) } }
            #if DEBUG
            if let mode = UserDefaults.standard.string(forKey: "autoplay") { autoplay(mode) }
            #endif
            do { try await Task.sleep(for: .milliseconds(100)) } catch { return }
        }
    }
    #if DEBUG
    private var autoplayAt: Date?
    /// Debug builds only: the launch argument `-autoplay call` or `-autoplay allin` plays for the person, to watch the table move.
    private func autoplay(_ mode: String) {
        guard let room else { create(opponents: max(1, UserDefaults.standard.integer(forKey: "opponents")), name: "David"); return }
        let myTurn = room.actor >= 0 && room.players[room.actor].id == Self.playerID
        guard room.betweenHands || myTurn else { autoplayAt = nil; return }
        guard let at = autoplayAt else { autoplayAt = Date().addingTimeInterval(room.betweenHands ? 6 : 1.2); return }
        guard Date() >= at else { return }
        autoplayAt = nil
        if room.betweenHands {
            if room.players.first(where: { $0.id == Self.playerID })?.stack == 0 { rebuy() }
            start(); return
        }
        let view = room.snapshot(for: Self.playerID)
        let me = view.players[room.actor]
        if mode == "allin" && view.canRaise { action("raise", amount: me.stack + me.bet) }
        else { action(view.currentBet > me.bet ? "call" : "check") }
    }
    #endif
}
