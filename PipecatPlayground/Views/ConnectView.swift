import SwiftUI

/// The first screen: the bot's address, typed or scanned, and the recent bots. The transport comes
/// from the bot's `/status`, or from the user when that leaves more than one.
struct ConnectView: View {
    @Bindable var model: SessionModel
    @Binding var url: String
    let onConnect: (BotTarget) -> Void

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

                Section {
                    Button(action: connect) {
                        HStack(spacing: 8) {
                            if model.checking != nil {
                                ProgressView()
                                Text("Checking bot…")
                            } else {
                                Text("Connect")
                            }
                        }
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(url.trimmingCharacters(in: .whitespaces).isEmpty || model.checking != nil)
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
                                onConnect(BotTarget(url: bot.url, transport: bot.transport))
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(bot.url)
                                        .foregroundStyle(.primary)
                                    Text(bot.transport.label)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .disabled(model.checking != nil)
                            .contextMenu {
                                Button("Choose Transport…", systemImage: "arrow.left.arrow.right") {
                                    url = bot.url
                                    model.open(BotTarget(url: bot.url), pick: true)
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
                    if let target = BotTarget.parse(code) {
                        onConnect(target)
                    } else {
                        model.error = "That QR code holds no bot URL."
                    }
                }
            }
            .sheet(item: $model.choice) { choice in
                TransportPicker(choice: choice, onPick: model.choose)
            }
        }
    }

    private func connect() {
        if let target = BotTarget.parse(url) {
            onConnect(target)
        }
    }
}

/// Asks which transport to connect with, from those the bot and the app support, in a sheet at the
/// bottom of the screen sized to its content.
private struct TransportPicker: View {
    let choice: TransportChoice
    let onPick: (TransportKind) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var height: CGFloat = 280

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Choose a transport")
                .font(.title3.weight(.semibold))
            Text(choice.url)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)

            VStack(spacing: 0) {
                ForEach(Array(choice.options.enumerated()), id: \.element) { index, kind in
                    if index > 0 {
                        Divider().padding(.leading, 16)
                    }
                    Button {
                        onPick(kind)
                    } label: {
                        HStack {
                            Text(kind.label)
                                .foregroundStyle(.primary)
                            Spacer()
                            if kind == choice.lastUsed {
                                Text("Last used")
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 13)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
            .padding(.top, 12)

            Button("Cancel") {
                dismiss()
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
        }
        .padding(.horizontal, 16)
        .padding(.top, 24)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        .presentationDetents([.height(height)])
        .presentationDragIndicator(.visible)
        .presentationBackground(Color(.systemGroupedBackground))
    }
}
