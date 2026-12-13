# Contributing to Faro

Thanks for helping. There are three ways in, and none of them needs a Mac.

## 1. Test it and report what happens

Faro runs open models on very different hardware, so the most useful thing you
can send is how a model behaves on *your* device.

- **A model works, or doesn't:** open a
  [model report](https://github.com/PGSCOM/Faro/issues/new?template=model_report.yml).
  Include the device, the model's Hugging Face id and what happened.
- **Something is broken:** open a
  [bug report](https://github.com/PGSCOM/Faro/issues/new?template=bug_report.yml).
- **An idea:** open a
  [feature request](https://github.com/PGSCOM/Faro/issues/new?template=feature_request.yml).
  Small, focused ideas land faster than big ones.

Security problems go through [SECURITY.md](SECURITY.md), not public issues.

## 2. Translate

Translations happen on Weblate, in the browser. See
[docs/translating.md](docs/translating.md).

## 3. Code

You need Xcode 26.4+ on a Mac for this one.

```sh
brew install xcodegen
xcodegen generate        # after adding, removing or renaming any file
open Faro.xcodeproj
```

- Read [CLAUDE.md](CLAUDE.md) first: it explains how the app is put together and
  the traps already found (the inference actor, the `Sendable` boundary, the
  reasoning parser).
- Everything is in English: code, comments, commits, PRs and UI strings.
- New or changed UI text: run `python3 scripts/strings.py` and commit the
  regenerated `Faro/Localization/en.lproj/Localizable.strings`. The
  "Localization" section of CLAUDE.md explains the rules.
- Run the tests before opening a PR:

  ```sh
  xcodebuild test -project Faro.xcodeproj -scheme Faro \
    -destination 'platform=iOS Simulator,name=iPhone 17'
  ```

- Keep PRs small and about one thing. Say how you tested it, and on which
  device if it touches inference, since the simulator can't run MLX models.
- For anything big, open an issue first so we can agree on the approach.

By contributing you agree that your work is licensed under the
[Apache License 2.0](LICENSE), and to follow the
[Code of Conduct](CODE_OF_CONDUCT.md).
