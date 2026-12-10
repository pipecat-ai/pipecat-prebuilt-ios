import Foundation
import Observation
import PipecatClientIOS

/// A latency the bot reports, per service.
enum LatencyCategory: String, CaseIterable, Identifiable {
    case ttfb = "TTFB"
    case ttfa = "TTFA"
    case processing = "Processing"

    var id: String { rawValue }
}

/// The session's metrics: each service's latencies, in milliseconds, in the order they arrived, and
/// the usage totals.
@Observable
final class SessionMetrics {
    private static let maxPoints = 100

    /// Latencies by category, then by service.
    private(set) var latencies: [LatencyCategory: [String: [Double]]] = [:]

    private(set) var promptTokens = 0
    private(set) var completionTokens = 0
    private(set) var ttsCharacters = 0
    private(set) var sttSeconds = 0.0

    func clear() {
        latencies = [:]
        promptTokens = 0
        completionTokens = 0
        ttsCharacters = 0
        sttSeconds = 0
    }

    func add(_ metrics: PipecatMetrics) {
        metrics.ttfb?.forEach { add(.ttfb, processor: $0.processor, seconds: $0.value) }
        metrics.ttfa?.forEach { add(.ttfa, processor: $0.processor, seconds: $0.ttfa) }
        metrics.processing?.forEach { add(.processing, processor: $0.processor, seconds: $0.value) }
        metrics.tokens?.forEach {
            promptTokens += $0.promptTokens
            completionTokens += $0.completionTokens
        }
        metrics.characters?.forEach { ttsCharacters += $0.value }
        metrics.sttUsage?.forEach { sttSeconds += $0.value.audioSeconds }
    }

    private func add(_ category: LatencyCategory, processor: String, seconds: Double) {
        var series = latencies[category] ?? [:]
        series[processor] = Array(((series[processor] ?? []) + [seconds * 1000]).suffix(Self.maxPoints))
        latencies[category] = series
    }
}
