import Foundation
import PipecatClientIOS

/// Hands the client's callbacks to a `SessionModel` on the main queue, in the order they arrive.
///
/// Transports call the delegate from their own threads, and the model's state drives the UI, so it
/// only changes on the main thread. Each session gets its own `Callbacks`, so a client already left
/// can't reach the model.
final class Callbacks: PipecatClientDelegate, @unchecked Sendable {
    private weak var model: SessionModel?
    private let session: Int

    init(model: SessionModel, session: Int) {
        self.model = model
        self.session = session
    }

    private func run(_ body: @escaping @MainActor (SessionModel) -> Void) {
        DispatchQueue.main.async { [weak model, session] in
            MainActor.assumeIsolated {
                guard let model, model.isCurrent(session) else { return }
                body(model)
            }
        }
    }

    func onError(message: RTVIMessageInbound) {
        run { $0.onError(message: message) }
    }

    func onMessageError(message: RTVIMessageInbound) {
        run { $0.onMessageError(message: message) }
    }

    func onTransportStateChanged(state: TransportState) {
        run { $0.onTransportStateChanged(state: state) }
    }

    func onConnected() {
        run { $0.onConnected() }
    }

    func onDisconnected() {
        run { $0.onDisconnected() }
    }

    func onBotConnected(participant: Participant) {
        run { $0.onBotConnected(participant: participant) }
    }

    func onBotDisconnected(participant: Participant) {
        run { $0.onBotDisconnected(participant: participant) }
    }

    func onBotReady(botReadyData: BotReadyData) {
        run { $0.onBotReady(botReadyData: botReadyData) }
    }

    func onTrackStarted(track: MediaStreamTrack, participant: Participant?) {
        run { $0.onTrackStarted(track: track, participant: participant) }
    }

    func onTrackStopped(track: MediaStreamTrack, participant: Participant?) {
        run { $0.onTrackStopped(track: track, participant: participant) }
    }

    func onAvailableMicsUpdated(mics: [MediaDeviceInfo]) {
        run { $0.onAvailableMicsUpdated(mics: mics) }
    }

    func onMicUpdated(mic: MediaDeviceInfo?) {
        run { $0.onMicUpdated(mic: mic) }
    }

    func onLocalAudioLevel(level: Float) {
        run { $0.onLocalAudioLevel(level: level) }
    }

    func onRemoteAudioLevel(level: Float, participant: Participant) {
        run { $0.onRemoteAudioLevel(level: level, participant: participant) }
    }

    func onUserAudioLevel(data: AudioLevelData) {
        run { $0.onUserAudioLevel(data: data) }
    }

    func onBotAudioLevel(data: AudioLevelData) {
        run { $0.onBotAudioLevel(data: data) }
    }

    func onUserStartedSpeaking() {
        run { $0.onUserStartedSpeaking() }
    }

    func onUserStoppedSpeaking() {
        run { $0.onUserStoppedSpeaking() }
    }

    func onBotStartedSpeaking() {
        run { $0.onBotStartedSpeaking() }
    }

    func onBotStoppedSpeaking() {
        run { $0.onBotStoppedSpeaking() }
    }

    func onBotInterrupted() {
        run { $0.onBotInterrupted() }
    }

    func onUserMuteStarted() {
        run { $0.onUserMuteStarted() }
    }

    func onUserMuteStopped() {
        run { $0.onUserMuteStopped() }
    }

    func onUserInput(data: UserInputData) {
        run { $0.onUserInput(data: data) }
    }

    @available(*, deprecated)
    func onUserTranscript(data: PipecatClientIOS.Transcript) {
        run { $0.onUserTranscript(data: data) }
    }

    func onBotOutput(data: BotOutputData) {
        run { $0.onBotOutput(data: data) }
    }

    func onBotExpression(data: BotExpressionData) {
        run { $0.onBotExpression(data: data) }
    }

    func onBotDeliveryUpdated(data: BotDeliveryUpdatedData) {
        run { $0.onBotDeliveryUpdated(data: data) }
    }

    func onMetrics(data: PipecatMetrics) {
        run { $0.onMetrics(data: data) }
    }

    func onUserLlmText(data: UserLLMText) {
        run { $0.onUserLlmText(data: data) }
    }

    func onVadUserStartedSpeaking() {
        run { $0.onVadUserStartedSpeaking() }
    }

    func onVadUserStoppedSpeaking() {
        run { $0.onVadUserStoppedSpeaking() }
    }

    func onSystemLog(data: SystemLog) {
        run { $0.onSystemLog(data: data) }
    }

    func onBotLlmMarker(data: BotLLMMarkerData) {
        run { $0.onBotLlmMarker(data: data) }
    }

    func onSttRawText(data: STTRawTextData) {
        run { $0.onSttRawText(data: data) }
    }

    func onLlmRawText(data: LLMRawText) {
        run { $0.onLlmRawText(data: data) }
    }

    func onTtsRawText(data: TTSRawText) {
        run { $0.onTtsRawText(data: data) }
    }

    func onBotLlmStarted() {
        run { $0.onBotLlmStarted() }
    }

    func onBotLlmStopped() {
        run { $0.onBotLlmStopped() }
    }

    func onBotTtsStarted() {
        run { $0.onBotTtsStarted() }
    }

    func onBotTtsStopped() {
        run { $0.onBotTtsStopped() }
    }

    func onServerMessage(data: Any) {
        run { $0.onServerMessage(data: data) }
    }

    func onBotLlmSearchResponse(data: BotLLMSearchResponseData) {
        run { $0.onBotLlmSearchResponse(data: data) }
    }

    func onLLMFunctionCallStarted(data: LLMFunctionCallStartedData) {
        run { $0.onLLMFunctionCallStarted(data: data) }
    }

    func onLLMFunctionCallInProgress(data: LLMFunctionCallInProgressData) {
        run { $0.onLLMFunctionCallInProgress(data: data) }
    }

    func onLLMFunctionCallStopped(data: LLMFunctionCallStoppedData) {
        run { $0.onLLMFunctionCallStopped(data: data) }
    }

    func onParticipantJoined(participant: Participant) {
        run { $0.onParticipantJoined(participant: participant) }
    }

    func onParticipantLeft(participant: Participant) {
        run { $0.onParticipantLeft(participant: participant) }
    }
}
