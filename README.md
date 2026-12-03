<p align="center">
  <img src="Documentation/screenshots/readme/welcome.png" alt="EsyType welcome screen: Speak. It’s typed." width="640">
</p>

<h1 align="center">EsyType</h1>

<p align="center">
  <b>Private voice typing for macOS.</b> Hold a key, speak, and your words are typed into the app you’re using.<br>
  Speech is recognised <b>on your Mac</b> with <a href="https://github.com/ggml-org/whisper.cpp">whisper.cpp</a>: no account, no cloud, no audio leaves your Mac.
</p>

<p align="center">
  <a href="https://github.com/niksom406/EsyType/releases/latest"><b>⬇ Download for Mac</b></a>
  &nbsp;·&nbsp; Free and open source (MIT) &nbsp;·&nbsp; macOS 14 or later · Apple Silicon and Intel
</p>

---

EsyType is a menu-bar dictation app by **EsyAI**. It works in any app that takes text: Mail, Notes, Slack, Word,
your browser, your code editor. The speech engine runs locally on your Mac’s GPU (Metal), so dictation works offline
after a one-time model download, and nothing you say is ever sent anywhere.

> **Beta.** Tested on an Apple Silicon Mac (M4, macOS 26). Intel Macs and macOS 14–15 should work but haven’t been
> tested yet. Please [open an issue](https://github.com/niksom406/EsyType/issues) if something doesn’t.

## Contents

- [Download and install](#download-and-install)
- [How it works](#how-it-works)
- [Features](#features)
- [Shortcuts](#shortcuts)
- [Speech models](#speech-models)
- [Privacy](#privacy)
- [AI apps and Google Calendar (developers)](#ai-apps-and-google-calendar-developers)
- [Build from source](#build-from-source)
- [Contributing](#contributing)
- [Licence and credits](#licence-and-credits)

## Download and install

1. Download the latest **`EsyType-<version>.dmg`** from
   **[Releases](https://github.com/niksom406/EsyType/releases/latest)**.
   Current version: [EsyType 0.1.3](https://github.com/niksom406/EsyType/releases/download/v0.1.3/EsyType-0.1.3.dmg).
2. Open the .dmg and drag **EsyType** into **Applications**.
3. Open EsyType. Because it isn’t notarised by Apple yet, macOS says it can’t be opened. Go to
   **System Settings ▸ Privacy & Security**, scroll down and click **Open Anyway** next to EsyType. You do this once
   per version.
4. The welcome guide (about 2 minutes) walks you through:
   - **Microphone**: so EsyType can hear you while you dictate.
   - **Accessibility**: so it can type the text into your app. Without it, text is copied and you press ⌘V.
   - **Input Monitoring** (optional): only for the hold-to-talk key (Right ⌥).
   - **A speech model**: it recommends one for your Mac and downloads it once.

Every release lists its SHA-256 next to the .dmg. After installing a new version, macOS may ask for Accessibility and
Input Monitoring again, because those permissions are tied to the app’s signature.

## How it works

<p align="center">
  <img src="Documentation/screenshots/readme/pill-listening.png" alt="The recording pill while listening" width="460"><br>
  <img src="Documentation/screenshots/readme/pill-typed.png" alt="The pill after typing, with Copy and Undo" width="460">
</p>

1. **Hold Right ⌥ and speak.** A small pill appears at the bottom of the screen with your voice level.
2. **Let go.** EsyType transcribes on your Mac, cleans the text up, applies your dictionary, snippets and the style
   for that app, and types it where your cursor is.
3. **Check it.** The pill says where the text went, with **Copy** and **Undo** (⌃⌘Z). If no text field had focus,
   the text is copied instead and the pill tells you.

Prefer not to hold a key? Press **⌃⌥Space** (or double-tap Right ⌥) to dictate hands-free, and press again to stop.
**Esc** always cancels.

## Features

### Dictation in any app
Push to talk or hands-free, in 99 languages with auto-detect, or **translate to English** as you speak. Text Cleanup
removes fillers (“um”, “you know”) and stumbled repeats and fixes punctuation and capitals, without dropping names,
numbers or code words. Prefer the raw words? Switch Style to **Verbatim**.

### Style per app
<img src="Documentation/screenshots/readme/style.png" alt="Style page: a writing style for each app" width="720">

Choose how you sound in each app: **Professional** in Mail and Word, **Casual** in WhatsApp and Messages, or
Standard, Formal, Concise and your own Custom style. Apps are recognised by their identifier only, never by window
titles.

### Dictionary
<img src="Documentation/screenshots/readme/dictionary.png" alt="Dictionary page with words and corrections" width="720">

Teach EsyType your names, brands and jargon. **Words** are spelled exactly as you want them; **corrections** replace
what the engine hears (“kuber netes” → “Kubernetes”). When you fix a dictated word by hand, EsyType offers to add it.
Import and export as CSV or JSON.

### Snippets
<img src="Documentation/screenshots/readme/snippets.png" alt="Snippets page" width="720">

Say a trigger, get the full text: your signature, address, meeting link or standard reply. Snippets can fill in
`{date}`, `{time}` and `{day}`.

### History
<img src="Documentation/screenshots/readme/history.png" alt="History of dictations, stored on this Mac" width="720">

Every dictation, stored only on your Mac for as long as you choose (forever, 30 days, 7 days or not at all). Search,
filter by app or day, edit, copy, and export to CSV or JSON. Audio is never saved.

### Insights
<img src="Documentation/screenshots/readme/insights.png" alt="Insights: words dictated, speed, time saved, activity" width="720">

Your own numbers, worked out on your Mac: words dictated, speaking speed, time saved compared with typing, words per
day, an activity heatmap and the kinds of app you dictate into.

### EsyMeet (beta): meeting transcripts
<img src="Documentation/screenshots/readme/esymeet.png" alt="EsyMeet: record a meeting as You and Others" width="720">

Transcribe a meeting on your Mac: your microphone as **You** and everything the Mac plays as **Others** (macOS 14.2 or
later for Others). When Zoom, Teams, FaceTime, Slack or a browser starts using the microphone, EsyType can offer to
transcribe, but it never records until you press Start. Transcripts are kept on your Mac; meeting audio is never
kept. Tell everyone you’re transcribing: getting their consent is up to you.

### Scratchpad
Notes that save themselves as you write or dictate, with search and .txt / .md export.

### Settings
<img src="Documentation/screenshots/readme/settings.png" alt="Settings ▸ General: appearance and pill glass" width="720">

Light, dark or follow your Mac; **pill and prompt glass** (how see-through the pill is); shortcuts; microphone and a
5-second microphone test; start and stop sounds; model and language; how long History is kept; exactly which folders
hold your data, with their sizes; and **Delete all EsyType data**.

## Shortcuts

| Shortcut | What it does |
|---|---|
| Hold **Right ⌥**, speak, release | Push to talk (Right ⌘ or Right ⇧ instead, or off) |
| Double-tap **Right ⌥** | Hands-free; tap once to stop |
| **⌃⌥Space** | Hands-free: press to start, press again to stop |
| **Esc** | Cancel while recording; nothing is typed |
| **⌃⌘V** | Paste the last transcript again |
| **⌃⌘Z** | Undo the last dictation (while the text is unchanged) |

## Speech models

Models are OpenAI Whisper in the ggml format, downloaded once from
[huggingface.co/ggerganov/whisper.cpp](https://huggingface.co/ggerganov/whisper.cpp) at a pinned version and checked
against their published size and SHA-256 before use. EsyType recommends one for your Mac; you can add or remove
others in **Settings ▸ Models**.

| Model | Download |
|---|---|
| Whisper Base · Q8_0 | 81.8 MB |
| Whisper Small · Q8_0 | 264.5 MB |
| Whisper Large v3 Turbo · Q5_0 | 574 MB |
| Whisper Large v3 Turbo · Q8_0 | 874.2 MB |

Exact sizes and hashes are in [MODEL_REGISTRY.md](MODEL_REGISTRY.md).

## Privacy

- **Your voice stays on your Mac.** Audio is processed in memory and never written to disk.
- **No account, no analytics, no update checks.** EsyType goes online only to download the speech model you choose
  (and, for developers who set it up, to read Google Calendar; see below). Dictation never uses the network.
- **Your data is yours.** History, meetings, dictionary, snippets and notes are local files in
  `~/Library/Application Support/EsyType`, readable only by your user account. Settings ▸ History & Privacy shows
  every folder and can delete everything.
- **Transcripts are never logged.**

## AI apps and Google Calendar (developers)

EsyType includes a read-only Google Calendar connection and a local [MCP](https://modelcontextprotocol.io) server
(`EsyType --mcp`) so AI apps such as Claude Desktop, Claude Code and Cursor can read the upcoming events you choose
to share. Until EsyAI ships its own verified Google client, **Google Calendar is listed as planned** in
**Settings ▸ Connections** and appears only where a developer has installed their own OAuth client file.

<details>
<summary>Set it up with your own Google OAuth client</summary>

1. In [Google Cloud Console](https://console.cloud.google.com/), create or pick a project and enable the
   **Google Calendar API**.
2. Configure the **OAuth consent screen**: app name, support email, and the scope
   `https://www.googleapis.com/auth/calendar.events.owned.readonly`. While the app is in Testing, add the Google
   accounts that will connect as test users.
3. Create an **OAuth client ID** of type **Desktop app** and **Download JSON**.
4. Put it in place, private to you, then reopen Settings ▸ Connections and press **Connect**:
   ```bash
   install -m 600 ~/Downloads/client_secret_*.json ~/Library/Application\ Support/EsyType/google-oauth-client.json
   ```
   Never commit that file.

**What EsyType reads:** events in the next 7 days from your primary calendar, only when you open Connections or press
Refresh. Your sign-in is kept in the Keychain. **What AI apps can read:** nothing unless you turn on “Share calendar
with AI apps”; then titles and times only, and location, notes, attendees and links only if you also turn on
“Include event details”. AI apps can’t change your calendar or see your dictations, History, Dictionary, Snippets,
Scratchpad or audio. **Disconnect** deletes the sign-in and shared events at once.

Add EsyType to an AI app (Settings ▸ Connections shows the exact text for your copy):

```bash
claude mcp add --transport stdio esytype -- /Applications/EsyType.app/Contents/MacOS/EsyType --mcp
```

```json
{ "mcpServers": { "esytype": { "command": "/Applications/EsyType.app/Contents/MacOS/EsyType", "args": ["--mcp"] } } }
```

The JSON goes in Claude Desktop’s `claude_desktop_config.json` or Cursor’s `~/.cursor/mcp.json` (with
`"type": "stdio"`). ChatGPT connects only to remote MCP servers, so it can’t use EsyType’s local server.
</details>

## Build from source

EsyType is a Swift 6 package (SwiftUI and AppKit). You need macOS 14 or later and Apple’s Command Line Tools
(`xcode-select --install`); Xcode isn’t required.

```bash
git clone https://github.com/niksom406/EsyType.git
cd EsyType
Scripts/test.sh             # unit tests (Swift Testing)
Scripts/build-app.sh        # universal build/EsyType.app; the build number is the build time
Scripts/install-app.sh      # next release number (0.1.3 → 0.1.4), installs in /Applications, opens it
Scripts/make-dmg.sh         # build/EsyType-<version>.dmg and its SHA-256
Scripts/privacy-check.sh    # privacy checks against the running app
```

| Folder | What’s in it |
|---|---|
| `Sources/EsyType` | The app: menu bar, windows, pages, Settings, recording pill |
| `Sources/EsyTypeCore` | Tested logic: audio, history, dictionary, snippets, text cleanup, models, MCP server |
| `Sources/WhisperEngine` | The only code that talks to whisper.cpp |
| `Tests` | Unit and engine tests |
| `Documentation` | Test reports and screenshots |

Design and decisions: [ARCHITECTURE.md](ARCHITECTURE.md) · Product: [PRD.md](PRD.md) ·
Test results: [TESTING.md](TESTING.md) · Changes: [CHANGELOG.md](CHANGELOG.md).

## Contributing

Issues and pull requests are welcome. Please keep EsyType’s promises: speech recognised on the Mac only, no
analytics, no audio saved, and nothing logged that a user said. Run `Scripts/test.sh` before sending a change.

## Licence and credits

EsyType is **open source under the [MIT licence](LICENSE)**. © 2026 EsyAI.

- [whisper.cpp](https://github.com/ggml-org/whisper.cpp) (MIT) and OpenAI Whisper models (MIT).
- Barlow and Instrument Serif fonts (SIL Open Font License 1.1).

Full notices are in the app under **Settings ▸ About ▸ Acknowledgements** and in [LICENCES.md](LICENCES.md).

<sub>Screenshots are drawn by EsyType itself (its built-in screenshot renderer) with sample data, so no one’s real
dictations appear. On macOS 26 the live app also uses Liquid Glass, which the renderer can’t capture.</sub>
