import Foundation
import Observation

struct SessionEvent: Identifiable {
    let id: Int
    let time: Date
    let name: String
    let data: String?
}

/// The session's events, newest last, as the Events panel shows them.
@Observable
final class EventLog {
    private static let limit = 500

    private(set) var events: [SessionEvent] = []

    /// While paused, new events are dropped, so the list holds still to be read.
    var paused = false

    private var nextId = 0

    func add(_ name: String, _ data: String? = nil) {
        if paused {
            return
        }
        events.append(SessionEvent(id: nextId, time: Date(), name: name, data: data))
        nextId += 1
        if events.count > Self.limit {
            events.removeFirst(events.count - Self.limit)
        }
    }

    func clear() {
        events.removeAll()
    }
}
