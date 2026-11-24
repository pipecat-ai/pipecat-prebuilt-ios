import AVFoundation
import SwiftUI

@main
struct PipecatPlaygroundApp: App {
    @State private var model = SessionModel()

    var body: some Scene {
        WindowGroup {
            RootView(model: model)
        }
    }
}

/// Shows the Connect screen, or the session while there is one, and opens `pipecat://connect` links.
private struct RootView: View {
    @Bindable var model: SessionModel

    @State private var url = ""
    /// The transport picked on the Connect screen, for a scanned URL that names none.
    @State private var transport: TransportKind = .smallWebRTC

    var body: some View {
        Group {
            if model.inSession {
                SessionView(model: model, onToggleCamera: toggleCamera)
            } else {
                ConnectView(model: model, url: $url, transport: $transport, onConnect: connect)
            }
        }
        .onAppear {
            if let last = model.recent.first {
                url = last.url
                transport = last.transport
            }
            // `-connect <link>` among the launch arguments connects at once, as opening the link does.
            if let link = UserDefaults.standard.string(forKey: "connect"),
                let endpoint = BotEndpoint.parse(link, fallback: transport)
            {
                connect(endpoint)
            }
        }
        .onOpenURL { link in
            if let endpoint = BotEndpoint.parse(link.absoluteString, fallback: transport) {
                connect(endpoint)
            }
        }
    }

    private func connect(_ endpoint: BotEndpoint) {
        url = endpoint.url
        transport = endpoint.transport
        model.connect(endpoint)
    }

    /// Asks for the camera the first time it's turned on.
    private func toggleCamera() {
        if model.camEnabled || AVCaptureDevice.authorizationStatus(for: .video) == .authorized {
            model.toggleCamera()
            return
        }
        Task {
            if await AVCaptureDevice.requestAccess(for: .video) {
                model.toggleCamera()
            } else {
                model.error = "Allow the camera in Settings to show yourself to the bot."
            }
        }
    }
}
