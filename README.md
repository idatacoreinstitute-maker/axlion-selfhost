# Axlion Self-Host

**Your machine, your brain. No access code, no account, no company.**
Concept by **Afraz Hossain**, nine-year-old builder of Axlion. Two devices and a dream.

Axlion Self-Host is a desktop app (Windows / macOS) that runs entirely on your
own computer. There is no gate, no login, no subscription — it's YOUR Axlion.

## Pick your brain (first-run wizard)

1. **Local brain — free, private, offline.** Install [Ollama](https://ollama.com),
   then pull a model:
   - `ollama pull mistral` — Mistral 7B, ~4.1GB, wants 8GB+ RAM
   - `ollama pull llama3.2:3b` — lighter, ~2GB, weaker laptops OK
   - `ollama pull qwen2.5:7b` — strong coder, ~4.7GB
   The app detects Ollama at `localhost:11434` and lists your installed models.
   Once pulled, chat works fully offline.
2. **BYOK — bring your own key.** Paste your own API key for any
   OpenAI-compatible endpoint. The key is stored **only** in a config file on
   your machine (`axlion-selfhost-settings.json` in the app data folder).
   Axlion never uploads it anywhere.

## Make it yours — two routes

- **Easy route (no coding):** the **Customize** panel. Rename the app, drop in
  your logo, pick an accent color, change the welcome text. Saved locally,
  applies live.
- **Pro route (source code):** hit **Open source folder** and edit the actual
  HTML/CSS/JS in any code editor. Swap anything, rebuild, ship your version.

## Install

- **Windows:** unzip `Axlion Self-Host-0.1.0-win.zip`, run `Axlion Self-Host.exe`.
  (NSIS `Setup.exe` config is ready in `package.json` — `npm run dist:win` on a
  Windows machine or with Wine.) Unsigned build: SmartScreen may warn —
  "More info → Run anyway" if you trust where you got it.
- **macOS:** native **Swift** app (`swift/`, SwiftUI, macOS 13+), packaged as a
  universal (Intel + Apple Silicon) `.dmg`. Build it on a Mac or GitHub Actions:
  the **Build Axlion DMG (Swift)** workflow runs `swift test`, builds the DMG
  with `scripts/build-dmg.sh`, smoke-tests it (mount + signature + archs), and
  uploads it as an artifact. Unsigned/ad-hoc signed (no Apple Developer
  account, and never the Mac App Store — always DMG): right-click → Open the first time to pass Gatekeeper.
  Axlion Cloud is a placeholder tab for now — it still needs Stripe or Apple
  IAP — so the Mac app uses **Axlion BYOK** (or local Ollama) until then.
- **From source:** `npm install && npm start`, or `npm run serve` for the
  browser version at `http://127.0.0.1:3777`.

## License — MIT, do ANYTHING

MIT © Afraz Hossain. Fork it, rename it, change anything, even sell your
version — just keep the copyright notice. See [LICENSE](LICENSE).

*Note: Axlion Self-Host code is MIT. The separate
[pseudo-apis](https://github.com/idatacoreinstitute-maker/pseudo-apis) guide is
CC BY 4.0. Different project, different license — both the builder's choice.*
