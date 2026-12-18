import SwiftUI

/// The conversation as chat bubbles, kept scrolled to the newest message.
struct TranscriptList: View {
    let conversation: Conversation
    let mode: TextMode
    var bottomPadding: CGFloat = 0

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 10) {
                    ForEach(conversation.items) { item in
                        switch item {
                        case .user(let message):
                            Bubble(text: AttributedString(message.text), fromUser: true)
                                .opacity(message.final ? 1 : 0.6)
                        case .bot(let message):
                            let text = botText(message, mode: mode)
                            if !text.characters.isEmpty {
                                Bubble(text: text, fromUser: false, speaker: message.speaker)
                            }
                        }
                    }
                    Color.clear.frame(height: bottomPadding).id("end")
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: conversation.items.last.map(scrollKey)) {
                withAnimation(.easeOut(duration: 0.2)) {
                    proxy.scrollTo("end", anchor: .bottom)
                }
            }
        }
    }

    /// Changes whenever the newest message grows, so the list follows it.
    private func scrollKey(_ item: TranscriptItem) -> String {
        switch item {
        case .user(let message): "\(message.id):\(message.text.count)"
        case .bot(let message): "\(message.id):\(message.segments.map(\.spokenChars).reduce(0, +)):\(message.segments.count)"
        }
    }
}

/// The bot's text as `mode` shows it.
func botText(_ message: BotMessage, mode: TextMode) -> AttributedString {
    var result = AttributedString()
    for (index, segment) in message.segments.enumerated() {
        let separator = index == 0 ? "" : " "
        switch mode {
        case .karaoke:
            result += AttributedString(separator + segment.spoken)
            var unspoken = AttributedString(segment.unspoken)
            unspoken.foregroundColor = .secondary
            result += unspoken
        case .captions:
            if segment.spokenChars > 0 {
                result += AttributedString(separator + segment.spoken)
            }
        case .instant:
            result += AttributedString(separator + segment.text)
        }
    }
    return result
}

private struct Bubble: View {
    let text: AttributedString
    let fromUser: Bool
    /// The bot's voice that says the text, shown above it when the bot names one.
    var speaker: String? = nil

    var body: some View {
        HStack {
            if fromUser { Spacer(minLength: 48) }
            VStack(alignment: .leading, spacing: 4) {
                if let speaker {
                    Text(speaker)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .padding(.leading, 14)
                }
                bubble
            }
            if !fromUser { Spacer(minLength: 48) }
        }
    }

    private var bubble: some View {
        Text(text)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .foregroundStyle(fromUser ? Color.white : Color.primary)
                .background(
                    fromUser ? Color.accentColor : Color(.secondarySystemBackground),
                    in: RoundedRectangle(cornerRadius: 18)
                )
                .textSelection(.enabled)
    }
}

/// A field to type to the bot, as the web prebuilt's text input.
struct MessageInput: View {
    let onSend: (String) -> Void

    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 8) {
            TextField("Type a message", text: $text, axis: .vertical)
                .lineLimit(1...4)
                .focused($focused)
                .submitLabel(.send)
                .onSubmit(send)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(.regularMaterial, in: Capsule())
            Button(action: send) {
                Image(systemName: "arrow.up.circle.fill")
                    .font(.system(size: 34))
            }
            .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .accessibilityLabel("Send")
        }
    }

    private func send() {
        let message = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !message.isEmpty else { return }
        onSend(message)
        text = ""
    }
}
