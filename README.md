# Faro

Faro runs large language models on your iPhone or iPad, fully offline. Pick any
MLX model on Hugging Face (not just a fixed catalog), chat with it, and share it
with the other devices on your network.

## Features

- **Any MLX model.** Search Hugging Face and download any MLX repo. Faro checks
  that it looks loadable and fits in memory before downloading. It also ships
  with a short curated list (Qwen 3.5, Gemma 4, LFM 2.5) and Apple's on-device
  model when Apple Intelligence is available.
- **Vision and files.** Attach photos for vision models, and PDFs or text files
  as context.
- **Reasoning.** Thinking models show their reasoning separately from the answer,
  with an adjustable effort level.
- **Tools.** Built-in MCP client, so the model can call tools on MCP servers you
  configure, plus local skills.
- **Local server.** An OpenAI-compatible `/v1/chat/completions` endpoint on your
  LAN (bearer token, Bonjour discovery), so your laptop can use your phone's
  model.
- **Voice mode and Siri.** Hands-free voice conversations and an "Ask Faro"
  App Intent.
- **Private by design.** No accounts, analytics or tracking. See
  [PRIVACY.md](PRIVACY.md).

## Requirements

- iOS / iPadOS 26 or later.
- Apple Silicon with plenty of free RAM: A17 Pro or M-series recommended. A 4-bit
  3-4B model still takes several GB; small models (0.6-1.7 GB) work on more
  devices.

## Building

There is no committed `.xcodeproj`. It is generated from `project.yml` with
[XcodeGen](https://github.com/yonaskolb/XcodeGen):

```sh
brew install xcodegen
xcodegen generate
open Faro.xcodeproj
```

Requires Xcode 26.4+ (Swift 6.3, required by `mlx-swift`). The simulator builds
and runs the unit tests, but MLX inference needs a real device.

```sh
xcodebuild test -project Faro.xcodeproj -scheme Faro \
  -destination 'platform=iOS Simulator,name=iPhone 17'
```

[CLAUDE.md](CLAUDE.md) explains the architecture: the inference actor, the
reasoning parser, the local server and the MCP bridge.

## Installing

- **App Store / TestFlight:** coming soon.
- **Unsigned `.ipa`:** every push to `master` builds one in
  [GitHub Actions](.github/workflows/ios.yml) and attaches it to tagged
  releases. Re-sign it with [AltStore](https://altstore.io),
  [Sideloadly](https://sideloadly.io) or similar to install it.

Maintainers: App Store uploads are covered in [docs/app-store.md](docs/app-store.md).

## Translations

The app is in English and Spanish. Help translate it on
[Hosted Weblate](https://hosted.weblate.org/engage/faro/) (see
[docs/translating.md](docs/translating.md)).

[![Translation status](https://hosted.weblate.org/widget/faro/multi-auto.svg)](https://hosted.weblate.org/engage/faro/)

Weblate hosts free open source projects thanks to donations: you can support it
at [weblate.org/donate](https://weblate.org/donate/).

## Contributing

Testing, model reports, translations and code are all welcome: see
[CONTRIBUTING.md](CONTRIBUTING.md).

## License

Apache License 2.0. See [LICENSE](LICENSE) and [NOTICE](NOTICE).
© 2026 [Pablo García (PGSCOM)](https://pgscom.es)
