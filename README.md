# Pipecat Prebuilt for iOS

The iOS version of the [Pipecat prebuilt](https://github.com/pipecat-ai/pipecat-prebuilt): an app that talks to any Pipecat bot, without building a client. It calls the bot's `/start` endpoint with the same request as the web prebuilt at `/client`, so a bot that works there works here.

Ideal for development, debugging, and quick prototyping.

- **Connect:** type the bot's URL or scan a QR code, and connect. The app reads the bot's transports from the runner's `/status`, and asks between SmallWebRTC and Daily only when the bot supports both. Recent bots are kept for one-tap reconnects.
- **Session:** the bot fills the screen, with its video when it sends some and the conversation otherwise. The controls float over it: Mic, Camera, Audio (output), Panels and Leave. Tap the screen to hide or show them.
- **Panels:** the web console's panes in a sheet: Conversation (karaoke, captions or instant text), Metrics (latencies and usage), Events (every RTVI event, filterable) and Info.
- **Background:** the session keeps running, microphone included, when the app leaves the screen.

## Running a bot

Run a bot with Pipecat's development runner, listening on the local network so the phone reaches it:

```bash
python bot.py --host 0.0.0.0
```

The runner prints a QR code of the bot's link. Scan it with the app, or with the phone's camera, which opens the app. From the iOS Simulator, the computer is `localhost:7860`.

A link or QR code holding `pipecat://connect?url=<bot URL>` opens the app and connects; a QR code holding a plain URL connects the same way. Like the web prebuilt, the app reads the transports the bot was started with from the runner's `/status`. It connects right away when only one of them is one the app supports; otherwise it asks which to use, marking the one last used with that bot. A server without `/status` offers every transport the app supports. The recent list holds each bot once per transport used with it: tapping an entry connects with its transport if `/status` still lists it, and touching and holding one offers to choose its transport again. Links from older runners that add `&transport=<smallwebrtc|daily>` still work: the app uses that transport when `/status` lists it.

The same link passed as a launch argument, `-connect <link>`, connects as soon as the app starts. Add it to the scheme's arguments to skip the Connect screen while developing.

## Building

Requires Xcode 16 or later. Open `PipecatPlayground.xcodeproj` and run the `PipecatPlayground` scheme, or:

```bash
xcodebuild -project PipecatPlayground.xcodeproj -scheme PipecatPlayground \
  -destination 'platform=iOS Simulator,name=iPhone 17' build
```

The app gets [`PipecatClientIOS`](https://github.com/pipecat-ai/pipecat-client-ios), [`PipecatClientIOSDaily`](https://github.com/pipecat-ai/pipecat-client-ios-daily) and [`PipecatClientIOSSmallWebrtc`](https://github.com/pipecat-ai/pipecat-client-ios-small-webrtc) from GitHub, with Swift Package Manager.

To build with changes not yet released, add a checkout of the package as a local package, under **Package Dependencies**: a local package replaces the released package of the same name.
