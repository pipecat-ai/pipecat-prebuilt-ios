import Charts
import PipecatClientIOS
import SwiftUI

/// The web console's panes, in a sheet over the session.
struct PanelsView: View {
    @Bindable var model: SessionModel

    private enum Panel: String, CaseIterable, Identifiable {
        case conversation = "Conversation"
        case metrics = "Metrics"
        case events = "Events"
        case info = "Info"

        var id: String { rawValue }
    }

    @State private var panel: Panel = .conversation

    var body: some View {
        VStack(spacing: 0) {
            Picker("Panel", selection: $panel) {
                ForEach(Panel.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .padding(16)

            switch panel {
            case .conversation: ConversationPanel(model: model)
            case .metrics: MetricsPanel(metrics: model.metrics)
            case .events: EventsPanel(log: model.events)
            case .info: InfoPanel(model: model)
            }
        }
    }
}

private struct ConversationPanel: View {
    @Bindable var model: SessionModel

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Bot text").font(.subheadline).foregroundStyle(.secondary)
                Spacer()
                Picker("Bot text", selection: $model.textMode) {
                    ForEach(TextMode.allCases) { Text($0.rawValue).tag($0) }
                }
            }
            .padding(.horizontal, 16)
            TranscriptList(conversation: model.conversation, mode: model.textMode)
        }
    }
}

private struct MetricsPanel: View {
    let metrics: SessionMetrics

    @State private var usage = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Picker("Metrics", selection: $usage) {
                    Text("Performance").tag(false)
                    Text("Usage").tag(true)
                }
                .pickerStyle(.segmented)

                if usage {
                    UsageRow(label: "Prompt tokens", value: "\(metrics.promptTokens)")
                    UsageRow(label: "Completion tokens", value: "\(metrics.completionTokens)")
                    UsageRow(label: "TTS characters", value: "\(metrics.ttsCharacters)")
                    UsageRow(label: "STT audio", value: String(format: "%.1f s", metrics.sttSeconds))
                } else if metrics.latencies.isEmpty {
                    ContentUnavailableView(
                        "No metrics yet",
                        systemImage: "chart.xyaxis.line",
                        description: Text("The bot sends metrics when its pipeline enables them.")
                    )
                } else {
                    ForEach(LatencyCategory.allCases) { category in
                        if let series = metrics.latencies[category], !series.isEmpty {
                            LatencyChart(category: category, series: series)
                        }
                    }
                }
            }
            .padding(16)
        }
    }
}

private struct UsageRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack {
            Text(label)
            Spacer()
            Text(value).monospacedDigit().foregroundStyle(.secondary)
        }
        Divider()
    }
}

private struct LatencyChart: View {
    let category: LatencyCategory
    let series: [String: [Double]]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(category.rawValue).font(.headline)
            Chart {
                ForEach(series.keys.sorted(), id: \.self) { processor in
                    ForEach(Array((series[processor] ?? []).enumerated()), id: \.offset) { index, value in
                        LineMark(x: .value("Turn", index + 1), y: .value("ms", value))
                            .foregroundStyle(by: .value("Service", processor))
                        PointMark(x: .value("Turn", index + 1), y: .value("ms", value))
                            .foregroundStyle(by: .value("Service", processor))
                            .symbolSize(16)
                    }
                }
            }
            .chartYAxisLabel("ms")
            .chartLegend(position: .bottom, alignment: .leading)
            .frame(height: 180)
            ForEach(series.keys.sorted(), id: \.self) { processor in
                if let last = series[processor]?.last {
                    HStack {
                        Text(processor).font(.caption).lineLimit(1)
                        Spacer()
                        Text(String(format: "last %.0f ms", last)).font(.caption).monospacedDigit().foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
}

private struct EventsPanel: View {
    @Bindable var log: EventLog

    @State private var filter = ""
    @State private var expanded: Set<Int> = []

    private static let timeFormat: Date.FormatStyle = .dateTime.hour().minute().second().secondFraction(.fractional(3))

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                TextField("Filter events", text: $filter)
                    .textFieldStyle(.roundedBorder)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Button {
                    log.paused.toggle()
                } label: {
                    Image(systemName: log.paused ? "play.fill" : "pause.fill")
                }
                .accessibilityLabel(log.paused ? "Resume" : "Pause")
                Button(role: .destructive) {
                    log.clear()
                } label: {
                    Image(systemName: "trash")
                }
                .accessibilityLabel("Clear")
            }
            .padding(.horizontal, 16)

            List(filtered.reversed()) { event in
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(event.name).font(.callout.monospaced())
                        Spacer()
                        Text(event.time, format: Self.timeFormat).font(.caption2).foregroundStyle(.secondary)
                    }
                    if let data = event.data {
                        let isExpanded = expanded.contains(event.id)
                        Text(isExpanded ? data : Self.oneLine(data))
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                            .lineLimit(isExpanded ? nil : 1)
                            .textSelection(.enabled)
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    if expanded.contains(event.id) {
                        expanded.remove(event.id)
                    } else {
                        expanded.insert(event.id)
                    }
                }
            }
            .listStyle(.plain)
        }
    }

    /// Pretty-printed JSON joined onto one line, for a collapsed row.
    private static func oneLine(_ text: String) -> String {
        text.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .joined(separator: " ")
    }

    private var filtered: [SessionEvent] {
        let query = filter.trimmingCharacters(in: .whitespaces).lowercased()
        guard !query.isEmpty else { return log.events }
        return log.events.filter { $0.name.lowercased().contains(query) || ($0.data?.lowercased().contains(query) ?? false) }
    }
}

private struct InfoPanel: View {
    let model: SessionModel

    var body: some View {
        List {
            Section("Session") {
                if let endpoint = model.endpoint {
                    InfoRow(label: "Bot", value: endpoint.url)
                    InfoRow(label: "Transport", value: endpoint.transport.label)
                }
                InfoRow(label: "State", value: model.transportState.description)
            }
            if let ready = model.botReady {
                Section("Bot") {
                    InfoRow(label: "RTVI version", value: ready.version)
                    if let capabilities = ready.capabilities {
                        InfoRow(label: "Capabilities", value: describe(capabilities))
                    }
                }
                if let about = ready.about, case .object(let fields) = about, !fields.isEmpty {
                    Section("About") {
                        ForEach(fields.keys.sorted(), id: \.self) { key in
                            InfoRow(label: key, value: fields[key].flatMap { $0 }.map(describe) ?? "–")
                        }
                    }
                }
            }
        }
    }

    private func describe(_ capabilities: BotCapabilities) -> String {
        let named: [(String, Bool?)] = [
            ("audio in", capabilities.audioIn), ("audio out", capabilities.audioOut),
            ("video in", capabilities.videoIn), ("video out", capabilities.videoOut),
            ("screen in", capabilities.screenIn), ("metrics", capabilities.metrics),
        ]
        let enabled = named.filter { $0.1 == true }.map(\.0)
        return enabled.isEmpty ? "none" : enabled.joined(separator: ", ")
    }

    private func describe(_ value: Value) -> String {
        switch value {
        case .string(let text): return text
        case .number(let number): return number.rounded() == number ? String(Int(number)) : String(number)
        case .boolean(let flag): return flag ? "yes" : "no"
        default:
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
            return (try? encoder.encode(value)).map { String(decoding: $0, as: UTF8.self) } ?? "–"
        }
    }
}

private struct InfoRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label)
            Spacer()
            Text(value)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.trailing)
                .textSelection(.enabled)
        }
    }
}
