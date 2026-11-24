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

    /// The bot's `/start` endpoint. Accepts `host:port`, a base URL, or the `/client` page's URL.
    var startURL: URL? {
        var base = url.trimmingCharacters(in: .whitespaces)
        if !base.contains("://") {
            base = "http://\(base)"
        }
        base = base.trimmingSuffix("/")
        for suffix in ["/start", "/client"] where base.hasSuffix(suffix) {
            base = String(base.dropLast(suffix.count))
        }
        return URL(string: "\(base.trimmingSuffix("/"))/start")
    }

    /// Reads what a QR code or a link holds: `pipecat://connect?url=<bot URL>&transport=<id>`, or a
    /// plain bot URL, connected with `fallback`.
    static func parse(_ text: String, fallback: TransportKind) -> BotEndpoint? {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.isEmpty {
            return nil
        }
        if let components = URLComponents(string: value), components.scheme == "pipecat" {
            let query = components.queryItems ?? []
            guard let url = query.first(where: { $0.name == "url" })?.value else { return nil }
            let transport = TransportKind(name: query.first { $0.name == "transport" }?.value)
            return BotEndpoint(url: url, transport: transport ?? fallback)
        }
        return BotEndpoint(url: value, transport: fallback)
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
