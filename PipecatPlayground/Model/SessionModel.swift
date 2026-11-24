import Foundation
import Observation
import PipecatClientIOS
import PipecatClientIOSDaily
import PipecatClientIOSSmallWebrtc

/// The session with a bot: owns the `PipecatClient`, and turns its callbacks into the state the
/// screens show.
@MainActor
@Observable
final class SessionModel {
    private let recentBots = RecentBots()

    private(set) var recent: [BotEndpoint]

    @ObservationIgnored private var client: PipecatClient?
    @ObservationIgnored private var transport: Transport?
    /// The client holds its delegate weakly.
    @ObservationIgnored private var callbacks: Callbacks?

    /// Tells the current client's work from that of a client already left.
    @ObservationIgnored private var generation = 0

    /// The last spoken status logged for each segment, so progress updates log only once.
    @ObservationIgnored private var loggedStatus: [Int: BotOutputData.SpokenStatus?] = [:]

    private(set) var endpoint: BotEndpoint?
    private(set) var inSession = false
    private(set) var transportState: TransportState = .disconnected
    private(set) var botReady: BotReadyData?
    var error: String?

    private(set) var micEnabled = true
    private(set) var camEnabled = false
    private(set) var tracks: Tracks?
    private(set) var botSpeaking = false
    private(set) var localLevel: Float = 0
    private(set) var botLevel: Float = 0
    private(set) var audioDevices: [MediaDeviceInfo] = []
    private(set) var selectedAudio: MediaDeviceInfo?

    var textMode: TextMode = .karaoke

    let conversation = Conversation()
    let metrics = SessionMetrics()
    let events = EventLog()

    init() {
        recent = recentBots.load()
    }

    /// The bot's video, when it sends some. SmallWebRTC always has a bot video track, so the bot's
    /// capabilities (RTVI 2.2.0+) decide; without them, only Daily's track means the bot sends video.
    var botVideo: MediaTrackId? {
        guard let track = tracks?.bot?.video else { return nil }
        let sendsVideo = botReady?.capabilities?.videoOut ?? (endpoint?.transport == .daily)
        return sendsVideo ? track.id : nil
    }

    var localVideo: MediaTrackId? {
        camEnabled ? tracks?.local.video?.id : nil
    }

    func connect(_ endpoint: BotEndpoint) {
        leave()
        guard let startURL = endpoint.startURL else {
            error = "\(endpoint.url) isn't a bot URL."
            return
        }
        recent = recentBots.add(endpoint)

        self.endpoint = endpoint
        conversation.clear()
        metrics.clear()
        events.clear()
        loggedStatus = [:]
        error = nil
        botReady = nil
        tracks = nil
        micEnabled = true
        camEnabled = false

        generation += 1
        let session = generation
        let transport = endpoint.transport.createTransport()
        let client = PipecatClient(options: PipecatClientOptions(transport: transport, enableMic: true, enableCam: false))
        let callbacks = Callbacks(model: self, session: session)
        client.delegate = callbacks
        self.callbacks = callbacks
        self.client = client
        self.transport = transport
        inSession = true

        let request = APIRequest(endpoint: startURL, requestData: endpoint.transport.startRequestData)
        events.add("startBot", startURL.absoluteString)
        Task {
            do {
                try await client.initDevices()
                switch endpoint.transport {
                case .smallWebRTC:
                    let _: SmallWebRTCStartResult = try await client.startBotAndConnect(startBotParams: request)
                case .daily:
                    let _: DailyStartResult = try await client.startBotAndConnect(startBotParams: request)
                }
                guard session == generation else { return }
                refreshDevices()
            } catch {
                guard session == generation else { return }
                let message = (error as? RTVIError)?.localizedDescription ?? error.localizedDescription
                self.error = message
                events.add("error", message)
            }
        }
    }

    func leave() {
        guard let current = client else { return }
        client = nil
        transport = nil
        callbacks = nil
        current.delegate = nil
        generation += 1
        inSession = false
        botSpeaking = false
        Task {
            try? await current.disconnect()
            current.release()
        }
    }

    func forget(_ endpoint: BotEndpoint) {
        recent = recentBots.remove(endpoint)
    }

    func toggleMic() {
        let enable = !micEnabled
        micEnabled = enable
        Task { try? await client?.enableMic(enable: enable) }
    }

    func toggleCamera() {
        let enable = !camEnabled
        camEnabled = enable
        Task {
            try? await client?.enableCam(enable: enable)
            refreshTracks()
        }
    }

    func flipCamera() {
        guard let client else { return }
        guard let next = client.getAllCams().first(where: { $0.id != client.selectedCam?.id }) else { return }
        Task {
            try? await client.updateCam(camId: next.id)
            refreshTracks()
        }
    }

    func selectAudio(_ device: MediaDeviceInfo) {
        guard let client else { return }
        Task {
            try? await client.updateMic(micId: device.id)
            refreshDevices()
        }
    }

    func sendText(_ text: String) {
        guard let client else { return }
        if !botSupports(major: 2, minor: 3) {
            // Bots older than RTVI 2.3.0 don't echo text input back as user-input.
            conversation.onUserInput(text: text, final: true)
        }
        do {
            try client.sendText(content: text)
        } catch {
            events.add("error", error.localizedDescription)
        }
    }

    func refreshDevices() {
        guard let client else { return }
        audioDevices = client.getAllMics()
        selectedAudio = client.selectedMic
    }

    func isCurrent(_ session: Int) -> Bool {
        session == generation
    }

    private func refreshTracks() {
        tracks = transport?.tracks()
    }

    private func botSupports(major: Int, minor: Int) -> Bool {
        guard let version = botReady?.version.split(separator: ".").compactMap({ Int($0) }) else { return false }
        let botMajor = version.first ?? 0
        let botMinor = version.dropFirst().first ?? 0
        return botMajor > major || (botMajor == major && botMinor >= minor)
    }

    private func log(_ name: String) {
        events.add(name)
    }

    private func log<T: Encodable>(_ name: String, _ data: T) {
        events.add(name, Self.describe(data))
    }

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return encoder
    }()

    private static func describe<T: Encodable>(_ data: T) -> String {
        guard let json = try? encoder.encode(data) else { return String(describing: data) }
        return String(decoding: json, as: UTF8.self)
    }
}

/// The `/start` result each transport decodes into its connection parameters.
private typealias SmallWebRTCStartResult = PipecatClientIOSSmallWebrtc.SmallWebRTCStartBotResult
private typealias DailyStartResult = PipecatClientIOSDaily.DailyTransportConnectionParams

/// The client's callbacks, which `Callbacks` delivers on the main thread.
extension SessionModel {
    func onError(message: RTVIMessageInbound) {
        let text = message.data ?? "Unknown error"
        error = text
        events.add("error", text)
    }

    func onMessageError(message: RTVIMessageInbound) {
        events.add("messageError", message.data)
    }

    func onTransportStateChanged(state: TransportState) {
        transportState = state
        log("transportStateChanged", state.description)
    }

    func onConnected() {
        log("connected")
    }

    func onDisconnected() {
        botSpeaking = false
        log("disconnected")
    }

    func onBotConnected(participant: Participant) {
        events.add("botConnected", participant.name ?? (participant.local ? "local" : "remote"))
    }

    func onBotDisconnected(participant: Participant) {
        events.add("botDisconnected", participant.name ?? (participant.local ? "local" : "remote"))
    }

    func onBotReady(botReadyData: BotReadyData) {
        botReady = botReadyData
        log("botReady", botReadyData)
        refreshDevices()
        refreshTracks()
    }

    func onTrackStarted(track: MediaStreamTrack, participant: Participant?) {
        refreshTracks()
    }

    func onTrackStopped(track: MediaStreamTrack, participant: Participant?) {
        refreshTracks()
    }

    func onAvailableMicsUpdated(mics: [MediaDeviceInfo]) {
        refreshDevices()
    }

    func onMicUpdated(mic: MediaDeviceInfo?) {
        selectedAudio = mic
    }

    func onLocalAudioLevel(level: Float) {
        localLevel = level
    }

    func onRemoteAudioLevel(level: Float, participant: Participant) {
        botLevel = level
    }

    // The bot's own measures, sent when its pipeline enables them, for transports such as
    // SmallWebRTC that report no levels.
    func onUserAudioLevel(data: AudioLevelData) {
        localLevel = Float(data.value)
    }

    func onBotAudioLevel(data: AudioLevelData) {
        botLevel = Float(data.value)
    }

    func onUserStartedSpeaking() {
        log("userStartedSpeaking")
    }

    func onUserStoppedSpeaking() {
        log("userStoppedSpeaking")
    }

    func onBotStartedSpeaking() {
        botSpeaking = true
        log("botStartedSpeaking")
    }

    func onBotStoppedSpeaking() {
        botSpeaking = false
        conversation.onBotStoppedSpeaking()
        log("botStoppedSpeaking")
    }

    func onBotInterrupted() {
        log("botInterrupted")
    }

    func onUserMuteStarted() {
        log("userMuteStarted")
    }

    func onUserMuteStopped() {
        log("userMuteStopped")
    }

    func onUserInput(data: UserInputData) {
        conversation.onUserInput(text: data.text, final: data.final)
        log("userInput", data)
    }

    @available(*, deprecated)
    func onUserTranscript(data: PipecatClientIOS.Transcript) {
        // Bots on RTVI 2.3.0+ send user-input too, which onUserInput shows.
        if botSupports(major: 2, minor: 3) {
            return
        }
        conversation.onUserInput(text: data.text, final: data.final ?? false)
        log("userTranscript", data)
    }

    func onBotOutput(data: BotOutputData) {
        conversation.onBotOutput(data)
        if data.outputType == .word {
            return
        }
        if let segment = data.segmentId {
            if let logged = loggedStatus[segment], logged == data.spokenStatus {
                return
            }
            loggedStatus[segment] = data.spokenStatus
        }
        log("botOutput", data)
    }

    func onBotExpression(data: BotExpressionData) {
        events.add("botExpression", String(describing: data))
    }

    func onBotDeliveryUpdated(data: BotDeliveryUpdatedData) {
        events.add("botDeliveryUpdated", String(describing: data))
    }

    func onMetrics(data: PipecatMetrics) {
        metrics.add(data)
    }

    func onUserLlmText(data: UserLLMText) {
        log("userLlmText", data)
    }

    func onVadUserStartedSpeaking() {
        log("vadUserStartedSpeaking")
    }

    func onVadUserStoppedSpeaking() {
        log("vadUserStoppedSpeaking")
    }

    func onSystemLog(data: SystemLog) {
        log("systemLog", data)
    }

    func onBotLlmMarker(data: BotLLMMarkerData) {
        log("botLlmMarker", data)
    }

    func onSttRawText(data: STTRawTextData) {
        log("sttRawText", data)
    }

    func onLlmRawText(data: LLMRawText) {
        log("llmRawText", data)
    }

    func onTtsRawText(data: TTSRawText) {
        log("ttsRawText", data)
    }

    func onBotLlmStarted() {
        log("botLlmStarted")
    }

    func onBotLlmStopped() {
        log("botLlmStopped")
    }

    func onBotTtsStarted() {
        log("botTtsStarted")
    }

    func onBotTtsStopped() {
        log("botTtsStopped")
    }

    func onServerMessage(data: Any) {
        events.add("serverMessage", String(describing: data))
    }

    func onBotLlmSearchResponse(data: BotLLMSearchResponseData) {
        log("botLlmSearchResponse", data)
    }

    func onLLMFunctionCallStarted(data: LLMFunctionCallStartedData) {
        log("llmFunctionCallStarted", data)
    }

    func onLLMFunctionCallInProgress(data: LLMFunctionCallInProgressData) {
        log("llmFunctionCallInProgress", data)
    }

    func onLLMFunctionCallStopped(data: LLMFunctionCallStoppedData) {
        log("llmFunctionCallStopped", data)
    }

    func onParticipantJoined(participant: Participant) {
        events.add("participantJoined", participant.name ?? (participant.local ? "local" : "remote"))
    }

    func onParticipantLeft(participant: Participant) {
        events.add("participantLeft", participant.name ?? (participant.local ? "local" : "remote"))
    }
}
