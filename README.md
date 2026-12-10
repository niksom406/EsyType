<p align="center">
  <img src="Documentation/screenshots/readme/logo.png" alt="EsyType logo" width="128">
</p>

<h1 align="center">EsyType</h1>

<p align="center">
  <b>Private voice typing for your Mac.</b><br>
  Hold a key, speak, and your words appear in whatever app you’re using.<br>
  Recognised entirely on your Mac. No account, no cloud, no subscription.
</p>

<p align="center">
  <a href="https://github.com/niksom406/EsyType/releases/latest"><img src="https://img.shields.io/github/v/release/niksom406/EsyType?label=download&color=6E4AFF" alt="Latest release"></a>
  <img src="https://img.shields.io/badge/macOS-14%2B-black?logo=apple" alt="macOS 14 or later">
  <img src="https://img.shields.io/badge/Apple%20Silicon%20%26%20Intel-universal-555" alt="Universal: Apple Silicon and Intel">
  <a href="LICENSE"><img src="https://img.shields.io/badge/licence-MIT-2EA44F" alt="MIT licence"></a>
</p>

<p align="center">
  <a href="https://github.com/niksom406/EsyType/releases/latest"><b>⬇&nbsp; Download EsyType for Mac</b></a>
  &nbsp;·&nbsp; <a href="#install-in-2-minutes">Install guide</a>
  &nbsp;·&nbsp; <a href="#features">Features</a>
  &nbsp;·&nbsp; <a href="#faq-and-troubleshooting">FAQ</a>
</p>

<p align="center">
  <img src="Documentation/screenshots/readme/home.png" alt="EsyType home: Welcome back, your words and stats, and today’s dictations" width="880">
</p>

---

## Why EsyType

| | |
|---|---|
| 🔒 **Private by design** | Speech is recognised on your Mac with [whisper.cpp](https://github.com/ggml-org/whisper.cpp). Your voice never leaves it, and audio is never saved. |
| ⚡ **Fast and offline** | Runs on your Mac’s GPU (Metal). After a one-time model download, dictation works with no internet at all. |
| ✍️ **Works everywhere** | Mail, Notes, Slack, Word, your browser, your code editor: if it takes text, EsyType can type into it. |
| 🎯 **Sounds like you** | A writing style per app, your own dictionary, spoken snippets, and clean-up that removes “um”s without dropping names or numbers. |
| 🆓 **Free and open source** | MIT licence. No account, no analytics, no tracking, no paywall. |

> **Beta.** EsyType is tested on Apple Silicon (M4, macOS 26). Intel Macs and macOS 14–15 should work but haven’t been
> tested yet. If something doesn’t work, please [open an issue](https://github.com/niksom406/EsyType/issues).

## Contents

- [Install in 2 minutes](#install-in-2-minutes)
- [Quick start](#quick-start)
- [Features](#features)
- [Keyboard shortcuts](#keyboard-shortcuts)
- [Speech models](#speech-models)
- [Privacy](#privacy)
- [Updating and uninstalling](#updating-and-uninstalling)
- [FAQ and troubleshooting](#faq-and-troubleshooting)
- [For developers](#for-developers)
- [Support and contributing](#support-and-contributing)
- [Licence and credits](#licence-and-credits)

## Install in 2 minutes

### System requirements

| | |
|---|---|
| **macOS** | 14 Sonoma or later (EsyMeet’s “Others” track needs 14.2 or later) |
| **Mac** | Apple Silicon or Intel (one universal app) |
| **Disk** | About 85 MB to 875 MB for the speech model you choose |
| **Internet** | To download the app and a speech model, once; a daily version check you can switch off |

### 1. Download

Get the latest **`EsyType-<version>.dmg`** from **[Releases](https://github.com/niksom406/EsyType/releases/latest)**.

<details>
<summary>Optional: check the download is genuine</summary>

Each release lists the SHA-256 of its .dmg (and attaches it as a `.sha256` file). Compare it with yours:

```bash
shasum -a 256 ~/Downloads/EsyType-*.dmg
```

The two values must match exactly. If they don’t, delete the file and download it again.
</details>

### 2. Move it to Applications

Open the .dmg and drag **EsyType** into the **Applications** folder.

### 3. Open it for the first time

EsyType isn’t notarised by Apple yet, so the first time you open it macOS says it can’t be opened. To allow it:

1. Open **System Settings ▸ Privacy & Security**.
2. Scroll down and click **Open Anyway** next to EsyType, then confirm.

You do this once per version.

### 4. Follow the welcome guide

<img src="Documentation/screenshots/readme/welcome.png" alt="EsyType welcome screen: Speak. It’s typed." width="560">

A short guide sets everything up. EsyType asks only for what it needs:

| Permission | Why | Required? |
|---|---|---|
| **Microphone** | To hear you while you dictate, or while you transcribe a meeting you started | Yes |
| **Accessibility** | To type the text into your app. Without it, text is copied and you press ⌘V | Recommended |
| **Input Monitoring** | Only for the hold-to-talk key (Right ⌥). ⌃⌥Space works without it | Optional |

Finally, EsyType recommends a **speech model** for your Mac and downloads it once. That’s it: you’re ready to talk.

## Quick start

<p align="center">
  <img src="Documentation/screenshots/readme/pill-listening.png" alt="The recording pill while listening" width="460"><br>
  <img src="Documentation/screenshots/readme/pill-typed.png" alt="The pill after typing, with Copy and Undo" width="460">
</p>

1. **Click into any text field.**
2. **Hold Right ⌥ and speak.** A small pill appears at the bottom of the screen and shows your voice level.
3. **Let go.** EsyType transcribes on your Mac, tidies the text, applies your dictionary, snippets and the style for
   that app, and types it at your cursor.
4. **Check it.** The pill shows where the text went, with **Copy** and **Undo** (⌃⌘Z). If no text field had focus,
   the text is copied instead and the pill tells you.

Prefer not to hold a key? Press **⌃⌥Space** (or double-tap Right ⌥) to dictate hands-free, then press again to stop.
**Esc** always cancels.

## Features

### 🎙 Dictation in any app
Push to talk or hands-free, in 99 languages with automatic detection, or **translate to English** as you speak.
**Text Cleanup** removes fillers (“um”, “you know”) and stumbled repeats and fixes punctuation and capitals, without
dropping names, numbers or code words. Want your exact words? Switch Style to **Verbatim**.

### 🎨 A style for every app
<img src="Documentation/screenshots/readme/style.png" alt="Style page: a writing style for each app" width="720">

Sound **Professional** in Mail and Word and **Casual** in WhatsApp and Messages, or choose Standard, Formal, Concise or
your own Custom style. Apps are recognised by their identifier only, never by window titles.

### 📖 Personal dictionary
<img src="Documentation/screenshots/readme/dictionary.png" alt="Dictionary page with words and corrections" width="720">

Teach EsyType your names, brands and jargon. **Words** are spelled exactly as you want them; **corrections** replace
what the engine hears (“kuber netes” → “Kubernetes”). When you fix a dictated word by hand, EsyType offers to learn
it. Built-in lists already know common product names and misspellings. Import and export as CSV or JSON.

### ⚡ Snippets
<img src="Documentation/screenshots/readme/snippets.png" alt="Snippets page" width="720">

Say a short trigger, get the full text: your signature, address, meeting link or a standard reply. Snippets can fill
in `{date}`, `{time}` and `{day}`.

### 🕘 History
<img src="Documentation/screenshots/readme/history.png" alt="History of dictations, stored on this Mac" width="720">

Every dictation, kept only on your Mac for as long as you choose (forever, 30 days, 7 days or not at all). Search,
filter by app or day, edit, copy, and export to CSV or JSON. Audio is never saved.

### 📊 Insights
<img src="Documentation/screenshots/readme/insights.png" alt="Insights: words dictated, speed, time saved, activity" width="720">

Your own numbers, worked out on your Mac: words dictated, speaking speed, time saved compared with typing, words per
day, an activity heatmap and the kinds of app you dictate into.

### 👥 EsyMeet: meeting transcripts (beta)
<img src="Documentation/screenshots/readme/esymeet.png" alt="EsyMeet: record a meeting as You and Others" width="720">

Transcribe a meeting on your Mac: your microphone as **You** and everything the Mac plays as **Others**. When Zoom,
Teams, FaceTime, Slack or a browser starts using the microphone, EsyType can offer to transcribe, but it never records
until you press **Start**. Transcripts stay on your Mac; meeting audio is never kept. Search, rename and export past
meetings as text or Markdown.

> Please tell everyone in the meeting that you’re transcribing. Getting their consent is up to you.

### 📝 Scratchpad
Notes that save themselves as you type or dictate, with search and .txt / .md export.

### ⚙️ Settings that respect you
<img src="Documentation/screenshots/readme/settings.png" alt="Settings ▸ General: appearance and pill glass" width="720">

Light, dark or follow your Mac; how see-through the pill is; shortcuts; microphone choice with a 5-second test; start
and stop sounds; model and language; how long History is kept; exactly which folders hold your data and how big they
are; and a single **Delete all EsyType data** button.

## Keyboard shortcuts

| Shortcut | Action |
|---|---|
| Hold **Right ⌥**, speak, release | Push to talk (or use Right ⌘ / Right ⇧, or turn it off) |
| Double-tap **Right ⌥** | Hands-free; tap once to stop |
| **⌃⌥Space** | Hands-free: press to start, press again to stop |
| **Esc** | Cancel while recording; nothing is typed |
| **⌃⌘V** | Paste the last transcript again |
| **⌃⌘Z** | Undo the last dictation (while the text is unchanged) |

Change them in **Settings ▸ Shortcuts**.

## Speech models

EsyType uses OpenAI Whisper models in the ggml format, downloaded once from
[huggingface.co/ggerganov/whisper.cpp](https://huggingface.co/ggerganov/whisper.cpp) at a pinned version. Every file is
checked against its published size and SHA-256 before it’s used. EsyType recommends one for your Mac; add or remove
others any time in **Settings ▸ Models**. Larger models are more accurate but use more disk and memory.

| Model | Download size |
|---|---|
| Whisper Base · Q8_0 | 81.8 MB |
| Whisper Small · Q8_0 | 264.5 MB |
| Whisper Large v3 Turbo · Q5_0 | 574 MB |
| Whisper Large v3 Turbo · Q8_0 | 874.2 MB |

Exact sizes and hashes: [MODEL_REGISTRY.md](MODEL_REGISTRY.md).

## Privacy

Privacy isn’t a setting in EsyType; it’s how the app is built.

- **Your voice stays on your Mac.** Audio is processed in memory and never written to disk.
- **No account, no analytics.** EsyType goes online only to download the speech model you pick, to read the latest
  version number once a day (you can switch this off in Settings ▸ About), to send a message you write in
  **Help & contact** when you press Send, and, for developers who set it up, to read Google Calendar. Dictation never
  uses the network.
- **Your data is yours.** History, meetings, dictionary, snippets and notes are local files in
  `~/Library/Application Support/EsyType`, readable only by your user account.
- **Nothing you say is logged.** Transcripts never go into log files.
- **Delete your data in one click** from **Settings ▸ History & Privacy**, which also shows every folder EsyType
  uses and how big it is.

## Updating and uninstalling

**Update:** once a day EsyType reads the latest version number from this repository and, when a newer one is out,
shows **Download** on the Dictation page and in the menu-bar menu (switch it off in **Settings ▸ About**). It never
downloads or installs anything by itself. To update, download the new .dmg from
[Releases](https://github.com/niksom406/EsyType/releases/latest) and drag it into Applications, replacing the old
copy. Your history, dictionary and settings are kept. macOS may ask for Accessibility and Input Monitoring again,
because those permissions are tied to each build. Tip: click **Watch ▸ Custom ▸ Releases** on this repository to hear
about new versions.

**Uninstall:**
1. Quit EsyType and drag it from Applications to the Trash.
2. To remove your data and speech models too, delete the folder `~/Library/Application Support/EsyType`
   (in Finder: **Go ▸ Go to Folder…**). Export anything you want to keep first.
3. Optional: remove EsyType from **System Settings ▸ Privacy & Security ▸ Accessibility** and **Input Monitoring**.

## FAQ and troubleshooting

<details>
<summary><b>macOS says EsyType “can’t be opened” or is from an unidentified developer.</b></summary>

EsyType isn’t notarised by Apple yet. Go to **System Settings ▸ Privacy & Security**, scroll down and click
**Open Anyway** next to EsyType. You do this once per version.
</details>

<details>
<summary><b>The pill says “Copied — press ⌘V” instead of typing.</b></summary>

Either no text field had focus when you finished speaking, or EsyType doesn’t have **Accessibility** permission.
Check **System Settings ▸ Privacy & Security ▸ Accessibility** and make sure EsyType is switched on. After an update,
switch it off and on again.
</details>

<details>
<summary><b>Holding Right ⌥ does nothing.</b></summary>

The hold-to-talk key needs **Input Monitoring** permission (System Settings ▸ Privacy & Security ▸ Input Monitoring).
Without it, **⌃⌥Space** still works. You can also pick Right ⌘ or Right ⇧ in Settings ▸ Shortcuts.
</details>

<details>
<summary><b>It keeps getting a name or word wrong.</b></summary>

Add it to the **Dictionary**: as a word (spelled the way you want) or as a correction (“what it hears” → “what you
meant”). A larger speech model in Settings ▸ Models also helps.
</details>

<details>
<summary><b>Does it work offline?</b></summary>

Yes. Once the speech model is downloaded, dictation and meeting transcripts work with no internet connection.
</details>

<details>
<summary><b>Which languages are supported?</b></summary>

The 99 languages Whisper supports, with automatic detection, plus translating speech into English as you speak.
Choose a language in Settings ▸ Speech.
</details>

<details>
<summary><b>Is it really free? What’s the catch?</b></summary>

It’s free and open source under the MIT licence. There are no accounts, ads, analytics or paid tiers, and because
recognition runs on your Mac there are no server costs to pass on.
</details>

<details>
<summary><b>Is there a Windows version?</b></summary>

This repository is the macOS app only. The Mac and Windows versions share the same design.
</details>

Something else? [Open an issue](https://github.com/niksom406/EsyType/issues) with your Mac model, macOS version and
EsyType version (shown in Settings ▸ About).

## For developers

### AI apps and Google Calendar (MCP)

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

### Build from source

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

## Support and contributing

- **Found a bug or have an idea?** [Open an issue](https://github.com/niksom406/EsyType/issues).
- **Want to contribute?** Pull requests are welcome. Please keep EsyType’s promises: speech recognised on the Mac only,
  no analytics, no audio saved, and nothing logged that a user said. Run `Scripts/test.sh` before sending a change.
- **Like it?** A ⭐ on GitHub helps other people find EsyType.

## Licence and credits

EsyType is **open source under the [MIT licence](LICENSE)**. © 2026 EsyAI.

- [whisper.cpp](https://github.com/ggml-org/whisper.cpp) (MIT) and OpenAI Whisper models (MIT).
- Barlow and Instrument Serif fonts (SIL Open Font License 1.1).

Full notices are in the app under **Settings ▸ About ▸ Acknowledgements** and in [LICENCES.md](LICENCES.md).

<sub>Screenshots are drawn by EsyType itself (its built-in screenshot renderer) with sample data, so no one’s real
dictations appear. On macOS 26 the live app also uses Liquid Glass, which the renderer can’t capture.</sub>
