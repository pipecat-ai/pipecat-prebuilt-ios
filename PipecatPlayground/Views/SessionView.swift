import PipecatClientIOS
import SwiftUI

/// The session, laid out like a call: the bot's video fills the screen when it sends some, and the
/// conversation does otherwise. The controls float over it, and tapping the screen hides or shows them.
struct SessionView: View {
    @Bindable var model: SessionModel
    let onToggleCamera: () -> Void

    @State private var controlsVisible = true
    @State private var showPanels = false
    @State private var showAudio = false

    var body: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()

            if let video = model.botVideo, let endpoint = model.endpoint {
                VideoTrackView(track: video, transport: endpoint.transport)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture(perform: toggleControls)
                Caption(model: model)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, controlsVisible ? 110 : 40)
                    .allowsHitTesting(false)
            } else {
                VStack(spacing: 0) {
                    BotVisualizer(level: model.botLevel, speaking: model.botSpeaking)
                        .frame(height: 72)
                        .padding(.top, 56)
                    TranscriptList(conversation: model.conversation, mode: model.textMode, bottomPadding: 8)
                        .contentShape(Rectangle())
                        .onTapGesture(perform: toggleControls)
                    MessageInput(onSend: model.sendText)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                    Color.clear.frame(height: controlsVisible ? 84 : 0)
                }
            }

            VStack {
                HStack(alignment: .top) {
                    if let endpoint = model.endpoint {
                        StatusChip(transport: endpoint.transport, state: model.transportState)
                    }
                    Spacer()
                    if let local = model.localVideo, let endpoint = model.endpoint {
                        VideoTrackView(track: local, transport: endpoint.transport)
                            .frame(width: 96, height: 128)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(.white.opacity(0.6)))
                            .onTapGesture(perform: model.flipCamera)
                            .accessibilityLabel("Your camera. Tap to switch cameras.")
                    }
                }
                if let error = model.error {
                    ErrorBanner(message: error) { model.error = nil }
                }
                Spacer()
            }
            .padding(.horizontal, 16)

            if controlsVisible {
                ControlBar(
                    model: model,
                    onToggleCamera: onToggleCamera,
                    onAudio: { showAudio = true },
                    onPanels: { showPanels = true }
                )
                .frame(maxHeight: .infinity, alignment: .bottom)
                .padding(.bottom, 8)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: controlsVisible)
        .sheet(isPresented: $showPanels) {
            PanelsView(model: model)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showAudio) {
            AudioOutputs(model: model) { showAudio = false }
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
        }
    }

    private func toggleControls() {
        controlsVisible.toggle()
    }
}

private struct StatusChip: View {
    let transport: TransportKind
    let state: TransportState

    var body: some View {
        HStack(spacing: 6) {
            Text(transport.label).font(.footnote.weight(.semibold))
            Circle().fill(color).frame(width: 8, height: 8)
            Text(state.description).font(.footnote).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(.regularMaterial, in: Capsule())
    }

    private var color: Color {
        switch state {
        case .ready: .green
        case .error: .red
        case .disconnected, .disconnecting: .gray
        default: .orange
        }
    }
}

private struct ErrorBanner: View {
    let message: String
    let onDismiss: () -> Void

    var body: some View {
        HStack(alignment: .top) {
            Image(systemName: "exclamationmark.triangle.fill")
            Text(message).font(.callout)
            Spacer()
            Button(action: onDismiss) {
                Image(systemName: "xmark")
            }
            .accessibilityLabel("Dismiss")
        }
        .foregroundStyle(.white)
        .padding(12)
        .background(.red.opacity(0.9), in: RoundedRectangle(cornerRadius: 12))
    }
}

/// The bot's latest words over its video.
private struct Caption: View {
    let model: SessionModel

    var body: some View {
        if case .bot(let message) = model.conversation.items.last {
            let text = botText(message, mode: model.textMode == .instant ? .instant : .captions)
            if !text.characters.isEmpty {
                Text(message.speaker.map { AttributedString("\($0): ") + text } ?? text)
                    .font(.title3)
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(.black.opacity(0.55), in: RoundedRectangle(cornerRadius: 12))
                    .padding(.horizontal, 24)
            }
        }
    }
}

/// Bars that follow the bot's voice. While the bot speaks without reporting a level, they pulse.
struct BotVisualizer: View {
    let level: Float
    let speaking: Bool

    private static let weights: [CGFloat] = [0.45, 0.7, 0.9, 1, 0.9, 0.7, 0.45]

    var body: some View {
        TimelineView(.animation(paused: !speaking && level <= 0.01)) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            HStack(spacing: 6) {
                ForEach(Self.weights.indices, id: \.self) { index in
                    let pulse: CGFloat = speaking && level <= 0.01 ? 0.35 + 0.3 * sin(time * 8 + Double(index)) : 0
                    let amount = max(CGFloat(level) * 4, pulse)
                    Capsule()
                        .fill(Color.accentColor)
                        .frame(width: 8, height: 8 + 56 * min(amount, 1) * Self.weights[index])
                }
            }
            .frame(maxHeight: .infinity)
            .animation(.easeOut(duration: 0.1), value: level)
        }
        .accessibilityHidden(true)
    }
}

private struct ControlBar: View {
    let model: SessionModel
    let onToggleCamera: () -> Void
    let onAudio: () -> Void
    let onPanels: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            ControlButton(
                label: model.micEnabled ? "Mute" : "Unmute",
                icon: model.micEnabled ? "mic.fill" : "mic.slash.fill",
                active: model.micEnabled,
                ring: model.micEnabled ? min(max(model.localLevel, 0), 1) : 0,
                action: model.toggleMic
            )
            ControlButton(
                label: model.camEnabled ? "Stop camera" : "Start camera",
                icon: model.camEnabled ? "video.fill" : "video.slash.fill",
                active: model.camEnabled,
                action: onToggleCamera
            )
            ControlButton(label: "Audio", icon: "speaker.wave.2.fill", active: true, action: onAudio)
            ControlButton(label: "Panels", icon: "rectangle.stack.fill", active: true, action: onPanels)
            ControlButton(label: "Leave", icon: "phone.down.fill", active: true, destructive: true, action: model.leave)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.regularMaterial, in: Capsule())
    }
}

private struct ControlButton: View {
    let label: String
    let icon: String
    let active: Bool
    var destructive = false
    /// How loud the user is, from 0 to 1, shown as a ring that thickens and fades in, as on Android.
    var ring: Float = 0
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.title3)
                .frame(width: 50, height: 50)
                .foregroundStyle(destructive || !active ? Color.white : Color.primary)
                .background(background, in: Circle())
                .overlay {
                    Circle()
                        .strokeBorder(Color.accentColor.opacity(Double(ring)), lineWidth: 2 + 4 * CGFloat(ring))
                        .animation(.easeOut(duration: 0.1), value: ring)
                }
        }
        .accessibilityLabel(label)
    }

    private var background: Color {
        if destructive { return .red }
        return active ? Color(.tertiarySystemFill) : Color(.darkGray)
    }
}

/// The devices the bot's audio can play through.
private struct AudioOutputs: View {
    let model: SessionModel
    let onSelected: () -> Void

    var body: some View {
        NavigationStack {
            List(model.audioDevices, id: \.id.id) { device in
                Button {
                    model.selectAudio(device)
                    onSelected()
                } label: {
                    HStack {
                        Text(device.name).foregroundStyle(.primary)
                        Spacer()
                        if device.id == model.selectedAudio?.id {
                            Image(systemName: "checkmark").foregroundStyle(Color.accentColor)
                        }
                    }
                }
            }
            .overlay {
                if model.audioDevices.isEmpty {
                    ContentUnavailableView("No audio devices", systemImage: "speaker.slash")
                }
            }
            .navigationTitle("Audio")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
