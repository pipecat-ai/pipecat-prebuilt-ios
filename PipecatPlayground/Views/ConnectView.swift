import SwiftUI

/// The first screen: the bot's address, typed or scanned, the transport, and the recent bots.
struct ConnectView: View {
    @Bindable var model: SessionModel
    @Binding var url: String
    @Binding var transport: TransportKind
    let onConnect: (BotEndpoint) -> Void

    @State private var scanning = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("Talk to a Pipecat bot. Run it with `python bot.py --host 0.0.0.0`, then scan the QR code it prints or type its address.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .listRowBackground(Color.clear)
                }

                Section("Bot") {
                    TextField("Bot URL, such as 192.168.1.20:7860", text: $url)
                        .keyboardType(.URL)
                        .textContentType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.go)
                        .onSubmit(connect)
                    Button {
                        scanning = true
                    } label: {
                        Label("Scan QR code", systemImage: "qrcode.viewfinder")
                    }
                }

                Section("Transport") {
                    Picker("Transport", selection: $transport) {
                        ForEach(TransportKind.allCases) { kind in
                            Text(kind.label).tag(kind)
                        }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }

                Section {
                    Button(action: connect) {
                        Text("Connect")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(url.trimmingCharacters(in: .whitespaces).isEmpty)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }

                if let error = model.error {
                    Section {
                        Label(error, systemImage: "exclamationmark.triangle")
                            .foregroundStyle(.red)
                    }
                }

                if !model.recent.isEmpty {
                    Section("Recent") {
                        ForEach(model.recent, id: \.self) { bot in
                            Button {
                                onConnect(bot)
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(bot.url)
                                        .foregroundStyle(.primary)
                                    Text(bot.transport.label)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .swipeActions {
                                Button("Forget", role: .destructive) {
                                    model.forget(bot)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Pipecat Playground")
            .fullScreenCover(isPresented: $scanning) {
                QRScannerView { code in
                    scanning = false
                    if let endpoint = BotEndpoint.parse(code, fallback: transport) {
                        onConnect(endpoint)
                    } else {
                        model.error = "That QR code holds no bot URL."
                    }
                }
            }
        }
    }

    private func connect() {
        if let endpoint = BotEndpoint.parse(url, fallback: transport) {
            onConnect(endpoint)
        }
    }
}
