import Foundation
import Observation
import PipecatClientIOS

/// How the bot's text appears as it speaks.
enum TextMode: String, CaseIterable, Identifiable {
    /// All of the text, the spoken words darker than the rest.
    case karaoke = "Karaoke"
    /// Only the words spoken so far.
    case captions = "Captions"
    /// All of the text as soon as the bot has it.
    case instant = "Instant"

    var id: String { rawValue }
}

enum TranscriptItem: Identifiable {
    case user(UserMessage)
    case bot(BotMessage)

    var id: Int {
        switch self {
        case .user(let message): message.id
        case .bot(let message): message.id
        }
    }
}

struct UserMessage {
    let id: Int
    var text: String
    var final: Bool
}

struct BotMessage {
    let id: Int
    /// Who says the message, when the bot speaks with several voices (RTVI 2.5.0+).
    var speaker: String?
    var segments: [BotSegment]
}

/// A sentence, or text of another type, the bot said, and how much of it has been spoken.
struct BotSegment {
    let segmentId: Int?
    let text: String
    var spokenChars: Int

    var spoken: String { String(text.prefix(spokenChars)) }
    var unspoken: String { String(text.dropFirst(spokenChars)) }
}

/// The conversation, built from the bot's `user-input` and `bot-output` messages.
///
/// Sentences arrive before they're spoken. A bot on RTVI 2.0+ reports how far through each sentence
/// the voice is, by segment id; an older bot sends each word as it's spoken instead.
@Observable
final class Conversation {
    private(set) var items: [TranscriptItem] = []

    private var nextId = 0

    func clear() {
        items.removeAll()
    }

    func onUserInput(text: String, final: Bool) {
        if case .user(var last) = items.last, !last.final {
            last.text = text
            last.final = final
            items[items.count - 1] = .user(last)
        } else {
            items.append(.user(UserMessage(id: nextId, text: text, final: final)))
            nextId += 1
        }
    }

    func onBotOutput(_ data: BotOutputData) {
        switch data.outputType {
        case .word:
            onWordSpoken(data)
        case .token, .expressionSound, .expressionPause, .backchannel:
            break
        default:
            onText(data)
        }
    }

    /// Marks everything said so far as spoken, for a voice that reports no progress.
    func onBotStoppedSpeaking() {
        guard case .bot(var last) = items.last else { return }
        last.segments = last.segments.map { segment in
            var segment = segment
            if segment.segmentId == nil {
                segment.spokenChars = segment.text.count
            }
            return segment
        }
        items[items.count - 1] = .bot(last)
    }

    private func onText(_ data: BotOutputData) {
        let spokenChars: Int =
            if data.willBeSpoken == false || data.spokenStatus == .completed {
                data.text.count
            } else if let progress = data.spokenProgress {
                progress.accumulatedText.count
            } else {
                0
            }

        // A segment's progress can come after another voice's text started a newer message.
        if let segmentId = data.segmentId, let (item, index) = findSegment(segmentId),
            case .bot(var message) = items[item]
        {
            message.segments[index].spokenChars = max(message.segments[index].spokenChars, spokenChars)
            items[item] = .bot(message)
            return
        }

        let segment = BotSegment(segmentId: data.segmentId, text: data.text, spokenChars: spokenChars)
        let speaker = data.speaker?.label
        // A new voice starts its own message.
        guard case .bot(var message) = items.last, speaker == nil || speaker == message.speaker else {
            items.append(.bot(BotMessage(id: nextId, speaker: speaker, segments: [segment])))
            nextId += 1
            return
        }
        message.segments.append(segment)
        items[items.count - 1] = .bot(message)
    }

    /// The bot message holding the segment with `segmentId`, newest first, and the segment's index in it.
    private func findSegment(_ segmentId: Int) -> (Int, Int)? {
        for item in items.indices.reversed() {
            guard case .bot(let message) = items[item] else { continue }
            if let index = message.segments.firstIndex(where: { $0.segmentId == segmentId }) {
                return (item, index)
            }
        }
        return nil
    }

    private func onWordSpoken(_ data: BotOutputData) {
        guard case .bot(var message) = items.last,
            let index = message.segments.firstIndex(where: { $0.segmentId == nil && $0.spokenChars < $0.text.count })
        else { return }
        let segment = message.segments[index]
        let searchStart = segment.text.index(segment.text.startIndex, offsetBy: segment.spokenChars)
        guard let found = segment.text.range(of: data.text, range: searchStart..<segment.text.endIndex) else { return }
        message.segments[index].spokenChars = segment.text.distance(from: segment.text.startIndex, to: found.upperBound)
        items[items.count - 1] = .bot(message)
    }
}
