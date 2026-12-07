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

    var body: some View {
        Group {
            if model.inSession {
                SessionView(model: model, onToggleCamera: toggleCamera)
            } else {
                ConnectView(model: model, url: $url, onConnect: open)
            }
        }
        .onAppear {
            if let last = model.recent.first {
                url = last.url
            }
            // `-connect <link>` among the launch arguments connects at once, as opening the link does.
            if let link = UserDefaults.standard.string(forKey: "connect"),
                let target = BotTarget.parse(link)
            {
                open(target)
            }
        }
        .onOpenURL { link in
            if let target = BotTarget.parse(link.absoluteString) {
                open(target)
            }
        }
    }

    private func open(_ target: BotTarget) {
        url = target.url
        model.open(target)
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
