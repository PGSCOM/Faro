# Translating Faro

Faro is translated on [Hosted Weblate](https://hosted.weblate.org/projects/faro/),
in the browser: sign in, pick your language and start. If your language isn't
listed, use "Start new translation". Weblate sends finished work back to this
repository as a pull request, so you don't need Git, a Mac or Xcode.

## Guidelines

- **Placeholders stay exactly as they are.** `%@` is replaced by a value (a model
  name, a size, a number) and `${applicationName}` by "Faro". Move them wherever
  your grammar needs them, but don't change, add or remove them: CI rejects the
  translation if they don't match English.
- **Keep the tone short and plain.** Faro talks like a calm tool, not a mascot.
  Prefer your platform's usual wording: look at how iOS itself says "Settings",
  "Delete" or "Cancel" in your language.
- **Keep `…`** (one character) where English has it: it means "in progress".
- **Don't translate** product and model names (Faro, Hugging Face, MCP, Qwen,
  Gemma, Apple Intelligence) or technical terms that stay in English in your
  language (token, prompt, Top-K).
- Each string shows the source file it comes from. If the context isn't clear,
  ask in the string's comments on Weblate.

There are three files:

| File | What it holds |
|---|---|
| `Localizable.strings` | Everything in the app |
| `InfoPlist.strings` | iOS permission prompts (microphone, photos…) |
| `AppShortcuts.strings` | Siri phrases ("Ask Faro") |

## For maintainers: setting up Weblate

Done once, on [hosted.weblate.org](https://hosted.weblate.org):

1. Request a project on the free **Libre** plan for open source projects.
2. Add a webhook to the repository: payload URL
   `https://hosted.weblate.org/hooks/github/`, content type JSON, push events
   only. (The Hosted Weblate GitHub app is the alternative, but linking it to
   the Weblate account didn't work for this project.)
3. Create one component per file, all with these settings:

   | Setting | Value |
   |---|---|
   | Version control | GitHub (pull requests from Weblate's fork) |
   | Repository | `https://github.com/PGSCOM/Faro.git` |
   | Branch | `master` |
   | File format | iOS strings (UTF-8) |
   | Source language | English |
   | Monolingual base language file | `Faro/Localization/en.lproj/<file>` |
   | File mask | `Faro/Localization/*.lproj/<file>` |
   | Template for new translations | `Faro/Localization/en.lproj/<file>` |

   where `<file>` is `Localizable.strings`, `InfoPlist.strings` or
   `AppShortcuts.strings`.
4. Add-ons: "Squash Git commits" (one commit per language per PR).

## How a translation reaches the app

1. A translator saves strings on Weblate.
2. Weblate opens or updates a pull request against `master`.
3. CI runs `python3 scripts/strings.py --check`, which fails if a placeholder
   is broken, and builds the app. A new language folder (`fr.lproj`…) is picked
   up automatically, because `xcodegen generate` scans `Faro/Localization`.
4. Once CI is green, `.github/workflows/weblate-automerge.yml` merges it on
   its own (only PRs opened by the `weblate` bot, and only at the commit CI
   tested). The next TestFlight build ships it.

When developers change UI text, they regenerate
`en.lproj/Localizable.strings`. Weblate picks up the new and changed English
strings on its own, and marks the affected translations for review.
