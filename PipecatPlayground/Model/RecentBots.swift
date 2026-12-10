import Foundation

/// The bots connected to most recently, newest first.
struct RecentBots {
    private static let key = "recentBots"
    private static let limit = 5

    private let defaults = UserDefaults.standard

    func load() -> [BotEndpoint] {
        guard let data = defaults.data(forKey: Self.key) else { return [] }
        return (try? JSONDecoder().decode([BotEndpoint].self, from: data)) ?? []
    }

    /// Puts `endpoint` first, and returns the list as it now stands.
    func add(_ endpoint: BotEndpoint) -> [BotEndpoint] {
        save(Array(([endpoint] + load().filter { $0 != endpoint }).prefix(Self.limit)))
    }

    func remove(_ endpoint: BotEndpoint) -> [BotEndpoint] {
        save(load().filter { $0 != endpoint })
    }

    private func save(_ bots: [BotEndpoint]) -> [BotEndpoint] {
        if let data = try? JSONEncoder().encode(bots) {
            defaults.set(data, forKey: Self.key)
        }
        return bots
    }
}
