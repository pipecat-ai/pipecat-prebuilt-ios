import PipecatClientIOS
import PipecatClientIOSDaily
import PipecatClientIOSSmallWebrtc
import SwiftUI

/// A video track, drawn by the view of the transport it comes from.
struct VideoTrackView: View {
    let track: MediaTrackId
    let transport: TransportKind
    var fill = true

    var body: some View {
        switch transport {
        case .smallWebRTC:
            SmallWebRTCVideoViewSwiftUI(videoTrack: track, videoScaleMode: fill ? .fill : .fit)
        case .daily:
            VoiceClientVideoViewSwiftUI(voiceClientTrack: track, videoScaleMode: fill ? .fill : .fit)
        }
    }
}
