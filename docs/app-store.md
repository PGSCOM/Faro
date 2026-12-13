# Publishing Faro on the App Store

All of this happens in the browser: no Mac needed. GitHub Actions builds and
uploads the app (`.github/workflows/release.yml`).

## 1. Account and app (once)

1. Enroll in the [Apple Developer Program](https://developer.apple.com/programs/)
   (USD 99/year). As an individual, your name is shown as the seller.
2. In [Identifiers](https://developer.apple.com/account/resources/identifiers/list),
   register the App ID `app.faro.ios` and enable the
   **Increased Memory Limit** capability (the app needs it to load large models).
3. In [App Store Connect](https://appstoreconnect.apple.com) → Apps → "+", create
   the app with that bundle id. The name must be unique across the whole store:
   if "Faro" is taken, try "Faro: Local AI" or similar (30 characters max).

## 2. API key for CI (once)

1. App Store Connect → Users and Access → Integrations → Team Keys → generate a
   key with the **Admin** role (needed to create the distribution certificate
   in the cloud).
2. Download the `.p8` (it can only be downloaded once) and note the *Key ID* and
   *Issuer ID*.
3. In GitHub → Settings → Secrets and variables → Actions, create:

   | Secret | Value |
   |---|---|
   | `ASC_KEY_ID` | Key ID |
   | `ASC_ISSUER_ID` | Issuer ID |
   | `ASC_KEY_P8_BASE64` | output of `base64 -w0 AuthKey_XXXX.p8` |
   | `DEVELOPMENT_TEAM` | Team ID (developer.apple.com → Membership) |

## 3. Uploading a version

```sh
# bump MARKETING_VERSION in project.yml if needed, then:
git tag v0.1.0 && git push origin v0.1.0
```

The "Upload to App Store Connect" workflow archives, signs and uploads. The
build number is the workflow's run number. About 15 minutes later it shows up
in TestFlight; test it on your iPad before sending it to review.

## 4. Store listing

- **Privacy policy**: `https://github.com/PGSCOM/MLXChat/blob/master/PRIVACY.md`
  (also linked inside the app, in Settings).
- **Support URL**: `https://github.com/PGSCOM/MLXChat/issues`
- **App privacy**: "Data Not Collected".
- **Availability**: deselect **China mainland**. Generative AI there needs an
  MIIT license and Apple rejects it without one.
- **Age rating**: answer the AI and unrestricted-content questions honestly.
  Faro downloads any Hugging Face model and does not filter its output, so
  **18+** is the expected result. Rating it lower is the easiest way to get
  rejected.
- **Screenshots**: 6.9" iPhone **and** 13" iPad (the app is universal). Show the
  app in use (a conversation, the model browser, voice mode), not just the
  start screen.
- **Text**: don't use "ChatGPT", "GPT", "Gemini", "Claude"… in the name or
  keywords. Naming the downloadable models (Qwen, Gemma) in the description is
  fine.

## 5. Notes for the reviewer (paste into App Review Information)

```
WHAT IT IS
Faro runs open language models (MLX) entirely on the device. There are no
accounts, no backend of our own and no IAP. Models are weights (data), not
executable code: they are downloaded from Hugging Face and run by the MLX
engine bundled in the binary. The interface is in Spanish.

HOW TO TEST IT
1. Open the app. The empty screen says the first message will download the
   default model (Qwen 3.5 · 2B, 1.7 GB); send a message and it answers as
   soon as the download finishes.
2. Faster: model menu (top bar) → "Descargar otro modelo" (download another
   model) → "Qwen 3.5 · 0.8B" (0.6 GB), or Apple's model if the device has
   Apple Intelligence (no download).
3. Voice mode: waveform button in the top bar (asks for microphone and speech
   recognition).
4. Local server (optional): Configuración (Settings) → Servidor local. Exposes
   a token-protected, OpenAI-compatible API on the local network so the user's
   own devices can use the model. Off at launch.
5. MCP tools (optional): users add their own MCP servers; none ship
   preconfigured.

EXTERNAL SERVICES
- huggingface.co: model search and download. No user content is sent.
- MCP servers configured by the user (none by default).

REGIONAL DIFFERENCES
None. Not distributed in China mainland.
```
