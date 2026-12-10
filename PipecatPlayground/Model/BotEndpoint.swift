import Foundation
import PipecatClientIOS
import PipecatClientIOSDaily
import PipecatClientIOSSmallWebrtc

/// A transport the app connects with. Each one starts the bot with the `/start` body the web
/// prebuilt sends for it, so a bot that works with `/client` works with the app.
enum TransportKind: String, CaseIterable, Codable, Identifiable {
    case smallWebRTC = "smallwebrtc"
    case daily = "daily"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .smallWebRTC: "SmallWebRTC"
        case .daily: "Daily"
        }
    }

    var startRequestData: Value {
        switch self {
        case .smallWebRTC: ["transport": "webrtc", "enableDefaultIceServers": true]
        case .daily: ["transport": "daily", "createDailyRoom": true]
        }
    }

    @MainActor
    func createTransport() -> Transport {
        switch self {
        case .smallWebRTC: SmallWebRTCTransport(iceConfig: nil)
        case .daily: DailyTransport()
        }
    }

    /// Reads a transport by its id, or by `webrtc`, the name Pipecat's runner gives SmallWebRTC.
    init?(name: String?) {
        guard let name = name?.lowercased() else { return nil }
        if name == "webrtc" {
            self = .smallWebRTC
        } else if let kind = TransportKind(rawValue: name) {
            self = kind
        } else {
            return nil
        }
    }
}

/// A bot to connect to: the address its runner listens on, and the transport to use.
struct BotEndpoint: Codable, Hashable {
    let url: String
    let transport: TransportKind

    /// The bot's `/start` endpoint.
    var startURL: URL? { BotURL.endpoint("start", of: url) }
}

/// A bot to reach, before its transport is known: `transport` is set only when a link or a recent
/// bot names one.
struct BotTarget: Hashable {
    let url: String
    var transport: TransportKind?

    /// Reads what a QR code or a link holds: `pipecat://connect?url=<bot URL>`, with an optional
    /// `&transport=<id>` that runners before `/status` add, or a plain bot URL.
    static func parse(_ text: String) -> BotTarget? {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.isEmpty {
            return nil
        }
        if let components = URLComponents(string: value), components.scheme == "pipecat" {
            let query = components.queryItems ?? []
            guard let url = query.first(where: { $0.name == "url" })?.value else { return nil }
            return BotTarget(url: url, transport: TransportKind(name: query.first { $0.name == "transport" }?.value))
        }
        return BotTarget(url: value)
    }
}

/// The endpoints of a bot's runner.
enum BotURL {
    /// The runner endpoint `name`, such as `start` or `status`. Accepts `host:port`, a base URL, or
    /// the `/client`, `/start` or `/status` URL.
    static func endpoint(_ name: String, of url: String) -> URL? {
        var base = url.trimmingCharacters(in: .whitespaces)
        if !base.contains("://") {
            base = "http://\(base)"
        }
        base = base.trimmingSuffix("/")
        for suffix in ["/start", "/client", "/status"] where base.hasSuffix(suffix) {
            base = String(base.dropLast(suffix.count))
        }
        return URL(string: "\(base.trimmingSuffix("/"))/\(name)")
    }
}

/// The transports a bot accepts, as its runner's `/status` lists them, the way the web prebuilt
/// reads them.
enum BotTransports {
    /// The runner listed its transports: those the app supports too, and every one it named.
    case known(supported: [TransportKind], offered: [String])
    /// No usable `/status`, as from a server other than Pipecat's runner: any of the app's
    /// transports may work.
    case unknown

    var supported: [TransportKind] {
        switch self {
        case let .known(supported, _): supported
        case .unknown: TransportKind.allCases
        }
    }

    /// Reads a `/status` answer such as `{"status": "ready", "transports": ["webrtc", "daily"]}`,
    /// keeping the app's order.
    init(status data: Data) {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let listed = object["transports"] as? [Any]
        else {
            self = .unknown
            return
        }
        let offered = listed.compactMap { $0 as? String }
        let kinds = Set(offered.compactMap { TransportKind(name: $0) })
        self = .known(supported: TransportKind.allCases.filter(kinds.contains), offered: offered)
    }

    /// Asks the bot's runner which transports it was started with. Never throws: a server without
    /// `/status`, or one that doesn't answer in time, is `unknown`.
    static func fetch(for url: String, timeout: TimeInterval = 4) async -> BotTransports {
        guard let statusURL = BotURL.endpoint("status", of: url) else { return .unknown }
        var request = URLRequest(url: statusURL)
        request.timeoutInterval = timeout
        guard let (data, response) = try? await URLSession.shared.data(for: request),
            (response as? HTTPURLResponse)?.statusCode == 200
        else { return .unknown }
        return BotTransports(status: data)
    }

    /// The transport to connect with, without asking: `named` if supported, or the only one
    /// supported. Nil when the user has to pick.
    func choose(named: TransportKind?) -> TransportKind? {
        if let named, supported.contains(named) {
            return named
        }
        return supported.count == 1 ? supported.first : nil
    }
}

private extension String {
    func trimmingSuffix(_ suffix: String) -> String {
        var value = self
        while value.hasSuffix(suffix) {
            value.removeLast(suffix.count)
        }
        return value
    }
}
