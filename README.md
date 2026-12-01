# EsyType

Private voice typing for macOS, by EsyAI. Hold a key, speak, and your words are typed into the app you're using.
Speech is recognised **on your Mac** with [whisper.cpp](https://github.com/ggml-org/whisper.cpp): no account,
no cloud, no audio leaves your Mac. Free.

> **Beta.** Tested on an Apple Silicon Mac (M4) with macOS 26. Intel Macs and macOS 14–15 should work but
> haven't been tested yet.

## Install

1. Download `EsyType-<version>.dmg` from [Releases](../../releases).
2. Open it and drag **EsyType** into **Applications**.
3. Open EsyType. macOS will say it can't be opened, because EsyType isn't notarised by Apple yet.
   Go to **System Settings ▸ Privacy & Security**, scroll down and click **Open Anyway** next to EsyType.
   You only do this once per version.
4. The welcome guide asks for:
   - **Microphone**: to hear you while you dictate.
   - **Accessibility**: to type the text into your app. Without it, text is copied and you press ⌘V.
   - **Input Monitoring** (optional): only for the hold-to-talk key (Right ⌥).
   - **A speech model**: it recommends one for your Mac (about 80 MB to 875 MB, downloaded once from Hugging Face
     and checked against its published SHA-256).

After installing a new version, macOS may ask for Accessibility and Input Monitoring again (they are tied to the
app's signature, which changes with each unsigned build).

## Use

| | |
|---|---|
| Hold **Right ⌥**, speak, release | Push to talk |
| **⌃⌥Space** | Hands-free: press to start, press again to stop |
| **Esc** | Cancel |
| **⌃⌘V** | Paste the last transcript again |

Change shortcuts, model, language (99 languages, or auto-detect), translation to English, and how long history is
kept in **Settings**. History is stored only on your Mac and can be cleared at any time.

## Privacy

- Audio is processed in memory and never saved.
- Network use: downloading speech models you choose and, only if you connect it, reading your Google Calendar.
  Dictation never uses the network.
- Transcripts are never written to logs. History is a local file readable only by your user account.
- No analytics, no account.

## Google Calendar and AI apps (optional)

**Settings ▸ Connections** can connect Google Calendar (read-only) and let AI apps that run local MCP servers
(Claude Desktop, Claude Code, Cursor) read your upcoming events. Everything is off until you turn it on.

**For now Google Calendar is listed as planned**, because EsyType doesn't ship its own Google client yet and normal
users shouldn't have to create one. It appears only on a Mac where a developer has put a client file in place by hand
(below); a calendar that is already connected stays, so it can always be disconnected.

- **What EsyType reads:** events in the next 7 days from your primary calendar, when you open Connections or press
  Refresh. Nothing syncs in the background. Events are kept in memory; your Google sign-in is kept in the Keychain.
- **What AI apps can read:** nothing, unless Google Calendar is connected **and** "Share calendar with AI apps" is on.
  Then: titles and times only. Location, notes, attendees and meeting links only if you also turn on
  "Include event details". AI apps can't change your calendar and can't see dictations, History, Dictionary,
  Snippets, Scratchpad or audio. The shared list is `~/Library/Application Support/EsyType/mcp-calendar.json`.
- **Disconnect** deletes the sign-in and shared events at once, then asks Google to revoke access.

### Setting up the Google OAuth client (developers only)

EsyType doesn't ship a Google client. To test the connector, you need your own:

1. In [Google Cloud Console](https://console.cloud.google.com/), create or pick a project and enable the
   **Google Calendar API**.
2. Configure the **OAuth consent screen** (Google Auth Platform): app name, support email, and add the scope
   `https://www.googleapis.com/auth/calendar.events.owned.readonly`. While the app is in Testing, add the Google
   accounts that will connect as test users. Publishing it for anyone needs Google's verification.
3. Create an **OAuth client ID** of type **Desktop app** and **Download JSON**.
4. Put it in place, private to you, then reopen Settings ▸ Connections and press **Connect**:
   ```bash
   install -m 600 ~/Downloads/client_secret_*.json ~/Library/Application\ Support/EsyType/google-oauth-client.json
   ```

Never commit that file.

### Adding EsyType to an AI app

Settings ▸ Connections ▸ Set up an AI app shows the exact text with the path to your copy of EsyType. For an app in
Applications:

- **Claude Desktop:** Settings ▸ Developer ▸ Edit Config, add to `claude_desktop_config.json`, then restart Claude:
  ```json
  { "mcpServers": { "esytype": { "command": "/Applications/EsyType.app/Contents/MacOS/EsyType", "args": ["--mcp"] } } }
  ```
- **Claude Code:**
  ```bash
  claude mcp add --transport stdio esytype -- /Applications/EsyType.app/Contents/MacOS/EsyType --mcp
  ```
- **Cursor:** the same JSON in `~/.cursor/mcp.json`, with `"type": "stdio"`.

ChatGPT connects only to remote MCP servers, so it can't use EsyType's local server.

## Build from source

Needs macOS 14+ and Apple's Command Line Tools (`xcode-select --install`); Xcode isn't required.

```bash
Scripts/build-app.sh        # universal build/EsyType.app, build number = build time
Scripts/install-app.sh      # build, then replace /Applications/EsyType.app (old copy to the Trash) and open it
Scripts/test.sh             # unit tests
Scripts/make-dmg.sh         # build/EsyType-<version>.dmg
Scripts/privacy-check.sh    # privacy checks against the running app
```

Design and decisions: [ARCHITECTURE.md](ARCHITECTURE.md). Test results: [TESTING.md](TESTING.md).
Changes: [CHANGELOG.md](CHANGELOG.md).

## Credits

- [whisper.cpp](https://github.com/ggml-org/whisper.cpp) (MIT) and OpenAI Whisper models (MIT).
- Barlow and Instrument Serif fonts (SIL Open Font License 1.1).

Full notices are in the app under **Settings ▸ About ▸ Acknowledgements** and in [LICENCES.md](LICENCES.md).

© 2026 EsyAI. EsyType's own code has no open-source licence yet; the app is free to download and use.
