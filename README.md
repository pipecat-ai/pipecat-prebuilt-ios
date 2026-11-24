# Pipecat Playground for iOS

The iOS version of the [Pipecat prebuilt](https://github.com/pipecat-ai/pipecat-prebuilt): an app that talks to any Pipecat bot, without building a client. It calls the bot's `/start` endpoint with the same request as the web prebuilt at `/client`, so a bot that works there works here.

- **Connect:** type the bot's URL or scan a QR code, pick SmallWebRTC or Daily, and connect. Recent bots are kept for one-tap reconnects.
- **Session:** the bot fills the screen, with its video when it sends some and the conversation otherwise. The controls float over it: Mic, Camera, Audio (output), Panels and Leave. Tap the screen to hide or show them.
- **Panels:** the web console's panes in a sheet: Conversation (karaoke, captions or instant text), Metrics (latencies and usage), Events (every RTVI event, filterable) and Info.
- **Background:** the session keeps running, microphone included, when the app leaves the screen.

## Running a bot

Run a bot with Pipecat's development runner, listening on the local network so the phone reaches it:

```bash
python bot.py --host 0.0.0.0
```

The runner prints a QR code of the bot's link. Scan it with the app, or with the phone's camera, which opens the app. From the iOS Simulator, the computer is `localhost:7860`.

A link or QR code holding `pipecat://connect?url=<bot URL>&transport=<smallwebrtc|daily>` opens the app and connects; without `transport`, the app uses the one picked on the Connect screen. A QR code holding a plain URL connects the same way.

The same link passed as a launch argument, `-connect <link>`, connects as soon as the app starts. Add it to the scheme's arguments to skip the Connect screen while developing.

## Building

Requires Xcode 16 or later. Open `PipecatPlayground.xcodeproj` and run the `PipecatPlayground` scheme, or:

```bash
xcodebuild -project PipecatPlayground.xcodeproj -scheme PipecatPlayground \
  -destination 'platform=iOS Simulator,name=iPhone 17' build
```

The app gets `PipecatClientIOSSmallWebrtc` and `PipecatClientIOSDaily` from GitHub. Two local packages take the place of what those depend on, for changes not yet released:

- `../pipecat-client-ios`: a checkout of [pipecat-client-ios](https://github.com/pipecat-ai/pipecat-client-ios) next to this repository, in place of the released `PipecatClientIOS`.
- `LocalPackages/daily-client-ios`: a link to the `local-build` package of a daily-ios checkout, in place of the released `daily-client-ios`. Its `Daily` keeps its copy of WebRTC under a prefix, so it can share the app with the WebRTC that SmallWebRTC uses. Build it with `scripts/local-build/build-daily-ios.sh` in that checkout, and point the link at it:

  ```bash
  ln -sfn <path to daily-x>/daily-ios/local-build LocalPackages/daily-client-ios
  ```

A local package replaces the released package of the same name. To build with the released versions instead, remove both local packages from the project, under **Package Dependencies**.
