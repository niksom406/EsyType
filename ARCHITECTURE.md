# EsyType architecture

Status: **as built, 0.1.0 beta (2026-11-22)**. This page describes the code as it is. Decisions and how they changed are recorded as ADRs in §7; where an early ADR and this page disagree, this page and the later ADR are current.

## 1. Goals that shape the design

1. Inference is **always local**. The network is used only to download the models the user chooses and, if the user connects it, to read their Google Calendar (ADR-30).
2. The speech engine sits behind **one small module** (`WhisperEngine`), so it can be replaced without touching the UI.
3. It runs on **Apple Silicon and Intel** within measured limits (Intel is built but not yet tested on real hardware).
4. **Minimal dependencies**: whisper.cpp is the only third-party runtime dependency.
5. **Testable core**: logic lives in `EsyTypeCore`, which `Scripts/test.sh` tests without any window.

## 2. System overview

```
                 ┌──────────────────────── EsyType.app (one process, menu-bar agent) ──────────────────────────┐
 shortcut ─────▶ │ Hotkeys ──▶ DictationController (@MainActor) ── rules in DictationMachine (pure, tested)      │
 (Carbon /       │               ├─▶ AudioRecorder (AVAudioEngine → 16 kHz mono Float32, in memory) ─▶ overlay   │
  event tap)     │               ├─▶ WhisperCppEngine (actor) ── whisper.framework (C API, Metal / CPU)           │
                 │               ├─▶ TextCleanup ─▶ HistoryModel ─▶ HistoryStore (SQLite, 0600)                 │
                 │               └─▶ TextInserter (AX focus check → pasteboard + ⌘V → restore; else copy)       │
                 │ ModelLibrary ─▶ ModelStore (URLSession download, SHA-256, atomic install) · Recommender       │
                 │ Permissions · Preferences (UserDefaults) · AppDelegate (status item, menu) · SwiftUI windows   │
                 └────────────────────────────────────────────────────────────────────────────────────────────────┘
```

## 3. Project layout (actual)

```
Package.swift              swift-tools 6.0, macOS 14; whisper pinned by URL + SHA-256 (binaryTarget)
Sources/
  EsyTypeCore/             logic with no windows: AudioRecorder, DictationMachine, Hardware (detector, DiskSpace),
                           HistoryStore, LevelMeter, ModelStore, Pasteboard (snapshot, ⌘V key), Recommender
                           (+ ModelCatalog), TextCleanup. Imports Foundation/AVFoundation/AppKit (pasteboard only).
  WhisperEngine/           WhisperEngine.swift: the ONLY code that imports whisper.cpp
  EsyType/                 the app (`EsyType --mcp` runs the local MCP server instead, ADR-30)
    App/                   main.swift, AppDelegate (menu, launch), WindowController, Permissions, Preferences,
                           Snapshots (Debug only)
    Connections/           Settings ▸ Connections: CalendarConnection (+ loopback OAuth redirect), ConnectionsPane
    Dictation/             DictationController, Hotkeys, TextInserter
    DesignSystem/          Brand (tokens, fonts), Components (glass, buttons, bars, keycaps)
    History/ Models/ Onboarding/ Overlay/ Windows/   SwiftUI screens and the overlay panel
Tests/
  EsyTypeCoreTests/        unit tests (Swift Testing)
  WhisperEngineTests/      engine tests; model tests run only for installed models; benchmarks are opt-in
    Fixtures/jfk.wav       11 s English clip (Hindi/Marathi clips still needed)
Resources/                 Fonts (OFL), Licences, AppIcon.icns
Support/                   Info.plist, EsyType.entitlements
Scripts/                   build-app.sh, make-dmg.sh, test.sh, privacy-check.sh, make-icon.swift
```

**Why a package rather than an `.xcodeproj`:** it builds and tests with the Command Line Tools (no Xcode on the development Mac). Xcode can open `Package.swift` directly later. See ADR-1.

## 4. Key components

### Speech engine boundary

`WhisperCppEngine` (actor) is the only type that touches whisper.cpp: `init(model:useGPU:threads:)`, `transcribe(_:language:translate:) -> Transcript`, `languages`. Only `DictationController` and the language list in Settings use it, and no C types leave the module. There is no `SpeechEngine` protocol: with one engine it would be an abstraction with a single implementation (Ponytail). Swapping engines means replacing this module and the two call sites, not the UI.

- `whisper_full` is a blocking call. It runs on the actor's executor (Swift's shared thread pool) for the length of the decode. Acceptable with one dictation at a time; a dedicated thread is the upgrade if more work runs concurrently.
- GPU: Metal on Apple Silicon (including under Rosetta). Intel: CPU with all physical cores (ADR-16).
- Model loaded on the first dictation (while the user speaks), unloaded after 10 idle minutes or on memory pressure.
- Not implemented: `abort_callback` (Esc during transcription drops the result but the decode finishes), voice-activity detection (VAD).

### AudioRecorder

`AVAudioEngine` input tap, converted by `AVAudioConverter` to 16 kHz mono Float32 (fed in the slice sizes the converter requests, ADR-13) and kept in memory, capped at the user's limit (default 20 minutes, hard cap 30 minutes ≈ 115 MB, ADR-17). Records from the chosen microphone (Core Audio UID) or follows the system default; a fresh `AVAudioEngine` per recording. Publishes a level per tap buffer (~20–25×/s). On an input configuration change it reinstalls the tap on the new input and keeps recording; it stops only when no input is left. **Nothing is written to disk.**

### Hotkeys

- **Hands-free toggle** (⌃⌥Space by default), **Esc** (only while dictating) and **⌃⌘V**: Carbon `RegisterEventHotKey`, no permission needed. If a shortcut can't be registered, the overlay says so.
- **Hold key** (Right ⌥ or Right ⌘): a listen-only `CGEventTap` on `flagsChanged`/`keyDown`, which needs **Input Monitoring**. It retries every 2 s until permission is given.
- Not implemented: `IsSecureEventInputEnabled()` detection, a free-form shortcut recorder (presets instead, ADR-15).

### TextInserter

1. Paste only if the app from recording start is still frontmost, Accessibility is allowed, the app reports a focused element (0.5 s AX timeout) and it isn't a password field. Otherwise copy and show "Copied".
2. Snapshot every pasteboard item and type, write the transcript marked transient + concealed, post ⌘V (layout-aware key) to that app.
3. After 500 ms, restore the snapshot only if the clipboard is still ours (ADR-14).

### Models

- `ModelCatalog`: the four recommendable files from `MODEL_REGISTRY.md` (bytes, SHA-256, pinned URL), checked against the registry by a test.
- `HardwareDetector`: architecture, Rosetta, CPU brand, physical memory, physical cores, free disk, macOS version. Not detected: available memory, Metal family.
- `Recommender`: pure function of the hardware profile and optional benchmarks. The app passes no benchmarks yet, so Turbo is never recommended automatically and Intel always gets Base.
- `ModelStore` (actor): streams to `.partial/<file>.part`, resumes with HTTP Range, retries transient errors, refuses duplicates, checks disk space, verifies exact size + SHA-256, installs by rename, writes `registry.json` (ADR-12).

### HistoryStore

System SQLite, WAL, files `0600`, columns id, created_at, text, language, duration_ms, model_id, app_bundle_id. Search is a substring scan (ADR-15). Retention is applied before every read and after every save.

### Settings

`UserDefaults` (`Preferences.swift` keys, `@AppStorage` in views). Nothing sensitive is stored there.

## 5. Concurrency model (Swift 6 strict, no warnings)

- UI, `DictationController`, `Hotkeys`, `ModelLibrary`, `HistoryModel`: `@MainActor`.
- `WhisperCppEngine`, `ModelStore`, `HistoryStore`: actors.
- Audio tap callback (an AVAudioEngine thread, not the real-time I/O thread): converts each buffer and appends under an `OSAllocatedUnfairLock`. It allocates per buffer, which is acceptable on this thread.
- Carbon and event-tap callbacks arrive on the main run loop and use `MainActor.assumeIsolated`.

## 6. Security and privacy architecture

- Network: `ModelStore` (HTTPS, pinned Hugging Face revision, SHA-256 verified) and, only after the user connects Google Calendar, `GoogleCalendarClient` (Google's OAuth and Calendar endpoints, ephemeral session, ADR-30). Never during dictation. No update checks, analytics or telemetry. `Scripts/privacy-check.sh` checks this.
- Credentials: Google tokens only in the login Keychain (one generic-password item, not synchronised). The OAuth client file is the owner's, in Application Support (0600), never in the app or repository.
- MCP: a stdio server started by the AI app (`EsyType --mcp`); no listening port. It reads one file the app writes from what the user approved, and nothing else.
- Logging: stages, timings and error messages only, never transcripts or audio. whisper.cpp's own logging and printing are switched off.
- Audio stays in memory and is released after transcription. History is a local `0600` SQLite file the user can clear.
- Hardened Runtime, non-sandboxed. Entitlements: `com.apple.security.device.audio-input`; builds not signed with a Developer ID also get `com.apple.security.cs.disable-library-validation` (ADR-13). Not notarised (owner's decision, 2026-11-22).

## 7. ADRs

### ADR-1: Build with Swift Package Manager, assemble the .app by script

- **Problem:** Xcode isn't installed, and only ~0.7–2.5 GB of disk is free (Xcode needs tens of GB). XCTest and `actool` aren't in the Command Line Tools. Swift Testing and `notarytool` are (verified).
- **Options:** (a) install Xcode and use an `.xcodeproj`; (b) SwiftPM + build script; (c) Tuist/XcodeGen (extra dependency).
- **Choice:** (b) now, and Xcode can open the package later with no migration.
- **Downsides:** no XCUITest without Xcode (UI tests become manual checklists plus snapshot-free logic tests), no asset catalogue (use `.icns` via `iconutil` and plain PNGs), and a hand-written Info.plist and signing script.
- **Migration:** if UI automation becomes essential, add an Xcode app target that depends on the same package.

### ADR-2: Minimum macOS 14 Sonoma

- whisper.cpp XCFramework minimum is 13.3 (verified via `LC_BUILD_VERSION`). The Observation framework (`@Observable`) and modern SwiftUI need 14. macOS 14 still supports many Intel Macs (2018+).
- Liquid Glass styling is used on macOS 26 with a material fallback on 14–15.

### ADR-3: whisper.cpp via the official prebuilt XCFramework

- Verified the `b5454` (v1.9.5-era) XCFramework: it contains a **`macos-arm64_x86_64`** slice (universal), headers `whisper.h`, `ggml-metal.h`, `ggml-cpu.h`, `ggml-blas.h`, and a GitHub-published SHA-256 `e57f8c48…92393b`.
- **Options:** XCFramework `binaryTarget` (pinned checksum) vs building from source with CMake (not installed) vs WhisperKit (Core ML, Apple Silicon only, no Intel).
- **Choice:** XCFramework, pinned by URL + checksum.
- **As built (Phase 4):** `Package.swift` `binaryTarget(name: "whisper")` with the b5454 URL and SHA-256, so SwiftPM verifies it on every resolve. The macOS slice is a universal dynamic framework (46 MB unzipped, links Metal, Accelerate and CoreML). `WhisperEngine` is the only target that depends on it. The app target doesn't link it until Phase 5, when `Scripts/build-app.sh` must copy `whisper.framework` into `Contents/Frameworks` and add an `@executable_path/../Frameworks` rpath.
- **Downsides:** a binary dependency, and we trust the upstream CI build. Mitigation: pin the version and verify the checksum. Option to build from source for release once Xcode/CMake are available.
- **Not chosen:** Apple `SpeechTranscriber` (macOS 26), because on this Mac it supports 30 locales with **no Hindi or Marathi** (verified). It could be a future optional engine for supported languages.

### ADR-4: SQLite3 (system) for history, not SwiftData

- Full-text search (FTS5), predictable migrations and simple testing. Zero dependencies. About 150 lines.
- SwiftData would avoid SQL but adds actor/`ModelContext` complexity under Swift 6 and has weaker search support.

### ADR-5: Hotkeys via Carbon RegisterEventHotKey + optional listen-only CGEventTap

- Carbon gives press/release for combinations with **no permission**. It's still the documented system-wide hotkey API on macOS.
- Modifier-only holds need an event tap (Input Monitoring). That's opt-in.
- Fn/🌐 and mouse buttons use `IOHIDManager` raw input (also Input Monitoring).
- The shortcut recorder rejects: too many keys, missing modifier (for combinations), left/right duplicates, combinations already registered, overlap between the push-to-talk and toggle shortcuts.
- Rejected: `NSEvent.addGlobalMonitorForEvents` (needs Accessibility, and can't consume events).

### ADR-6: Insert by pasteboard + synthetic ⌘V, with snapshot/restore

- The most compatible method across native, Electron and web apps. Wispr Flow's docs describe the same approach (temporary clipboard use, then restore).
- Additions from that research: post ⌘V to the PID captured when recording started (`CGEventPostToPid`), and keep a small per-app list that goes straight to the clipboard fallback (for example remote-desktop clients).
- Deliberately not adopted: reading surrounding text through `AXTextMarker` and tracking edits after insertion. Local Whisper doesn't need them, and they conflict with EsyType's privacy promise.
- Downsides: needs Accessibility, a brief clipboard change, and some apps block paste. Mitigations are described in §4.

### ADR-7: Developer ID distribution, non-sandboxed, Hardened Runtime

- App Sandbox prevents posting keyboard events and controlling other apps through Accessibility, which the core feature requires. So the Mac App Store is out of scope for MVP.
- Requires an Apple Developer Program membership (paid) for a Developer ID certificate and notarisation.

### ADR-8: No streaming partial results in MVP

- Push-to-talk utterances are short. Batch decoding on release is simpler and more accurate. Live partials can come later with `whisper_full` on sliding windows.

### ADR-10: AppKit app lifecycle with SwiftUI content (Phase 1)

- **Problem:** a menu-bar agent needs a status item, an onboarding window on first launch, a Settings window, and a non-activating floating panel. It must work on macOS 14.
- **Options:** (a) SwiftUI `App` with `MenuBarExtra`, `Window` and `Settings` scenes; (b) an AppKit `NSApplicationDelegate` (`main.swift`) that owns `NSStatusItem`, `NSWindow`/`NSPanel` hosting SwiftUI views.
- **Choice:** (b). It gives deterministic control of what opens at launch on macOS 14 (scene launch behaviour differs across 14/15/26). Opening Settings from an `NSMenu` works without `SettingsLink`. And the status-item icon can be animated later (Phase 5). Every screen is still SwiftUI.
- **Downsides:** a few dozen lines of window management. Settings is an `NSTabViewController` (toolbar style) rather than the SwiftUI `Settings` scene, but it looks the same.
- **Migration:** views are plain SwiftUI, so moving to scenes later only touches `AppDelegate`/`WindowController`.

### ADR-11: Toolchain limits without Xcode (Phase 1 findings)

- Swift Testing works with Command Line Tools, but only with extra search paths: use `Scripts/test.sh` (plain `swift test` fails with "no such module 'Testing'").
- SwiftUI's own macros (`@Entry`, `#Preview`) need Xcode's macro plugins and **don't compile**. Use classic `EnvironmentKey`. The Observation macro (`@Observable`) does work.
- Universal binary: `swift build --arch` is run once per architecture and merged with `lipo` (`Scripts/build-app.sh`).
- Visual checks: this session couldn't capture the screen, so Debug builds include `EsyType --render-snapshots <folder>` (offscreen PNGs). **Liquid Glass and the macOS 26 floating sidebar can't be captured offscreen**, so snapshots use the macOS 14–15 material fallback. Glass on screen still needs a manual look.

### ADR-12: Model downloads stream to a `.part` file and resume with an HTTP Range request (Phase 3)

- **Problem:** downloads must resume after a cancel, a crash or a dropped connection, with retries, a duplicate guard and exact size + SHA-256 checks.
- **Options:** `URLSessionDownloadTask` with resume data (as first planned) vs a data task that appends to `.partial/<file>.part` and sends `Range: bytes=<size>-` vs `URLSession.bytes` (byte-by-byte iteration, too slow for 874 MB).
- **Choice:** the data task (`ModelStore`, `Sources/EsyTypeCore/ModelStore.swift`). Resume works even after the app quits, because the state is just the partial file. A `206` response appends; any other success starts the file over. The finished file is hashed in 1 MB chunks (about a second for 874 MB), checked for exact size, then renamed into `Models/` (same volume, so atomic), and `registry.json` is written atomically.
- **Retries:** up to 3, after 2, 4 and 8 s, only for transient errors (timeouts, lost connection, offline, DNS, HTTP 429/5xx). A short response isn't retried; verification rejects it.
- **Downsides:** a server that ignores Range costs a full re-download (handled correctly, just slower). Partial files from cancelled downloads stay in `.partial/` until the download is resumed or the model is removed.
- **Migration:** none. `ModelStore` is the only code that writes in `Models/`.

### ADR-13: Phase 5 dictation pipeline decisions

- **Clipboard until Phase 6:** the transcript is copied (transient + concealed types) and the pill says "Copied". Pasting into the focused app needs Accessibility and the snapshot/restore logic of ADR-6.
- **Right ⌥ waits 150 ms** before the microphone starts, and is ignored with ⌘/⌃/⇧ or when another key follows. Without this every ⌥E or ⌥← flashed the mic indicator. Cost: speech in the first 150 ms of the hold is not captured.
- **Holds under 0.3 s are discarded** (`DictationMachine.minimumHold`).
- **Audio conversion feeds `AVAudioConverter` in the slice sizes it requests**: it reads at most 4,096 frames per callback and drops the rest of a larger buffer.
- **Model:** the recommended model if installed, else the first installed. Loaded on the first dictation while the user speaks, then kept loaded (`shortcut:` comment; idle unload in Phase 9).
- **Ad-hoc dev builds** get `com.apple.security.cs.disable-library-validation`, because library validation refuses an ad-hoc `whisper.framework` (no Team ID). Builds signed with a real identity (`ESYTYPE_SIGN_IDENTITY`) sign both with one team and don't get this entitlement.
- **Not done:** `abort_callback` (Esc during transcription drops the result but whisper.cpp finishes the current decode), secure-input detection, the double-tap latch.

### ADR-14: Phase 6 insertion decisions

- **When to paste:** the frontmost app is still the one from recording start, Accessibility is allowed, the app reports a focused element (0.5 s AX timeout), and it's not `AXSecureTextField`. Anything else copies instead. The focused element's role isn't checked further, because Chromium and Electron often report generic roles for editable text.
- **Restore after 500 ms** (not 250) because some apps read the clipboard late. Restore only if `changeCount` is still ours.
- **⌘V is posted with `.privateState` and explicit ⌘ flags**, so a modifier the user is still holding (⌃⌥ from the toggle) can't turn it into another shortcut.
- **Last transcript in memory only** (Paste Last Transcript, ⌃⌘V): if a paste lands nowhere, nothing is lost. History on disk comes in Phase 7.
- **The session ends before the paste starts**, so Esc can't interrupt the clipboard restore.
- `EsyTypeCore` now imports AppKit for `PasteboardSnapshot` (testable with a private pasteboard). It still has no windows or views.

### ADR-15: Phase 7 history and settings decisions

- **Search uses `instr(lower(text), lower(?))`, not FTS5.** FTS5's default tokenizer splits Devanagari at vowel signs, and one person's history is small enough to scan (`shortcut:` comment; FTS5 trigram if it ever isn't). Values are always bound, never put into SQL.
- **Columns:** id, created_at, text, language, duration_ms, model_id, app_bundle_id. `raw_text` and `latency_ms` from the plan were left out until something reads them (raw text matters only for Phase 8 refinement).
- **Saved before pasting** (PRD: "No lost transcript").
- **Shortcut presets instead of a recorder:** hold key Right ⌥ / Right ⌘ / Off, toggle ⌃⌥Space / ⌃⇧Space / ⌥Space / Off. A recorder would also need conflict detection and validation (ADR-5); presets cover the need with far less code. Changes apply immediately on any defaults change.
- **Defaults:** history 30 days, source app on, filler removal on (English only), language auto, translate off.

### ADR-16: Phase 9 performance decisions and an open question

- **Unload** after 10 idle minutes and on `DispatchSource` memory-pressure warnings, only when idle. Reload costs 0.1–0.8 s.
- **Backend:** Metal when `hw.optional.arm64` (including under Rosetta), CPU on Intel. Threads: whisper's default 4 with Metal (measured best), all physical cores on CPU (measured 19 % faster).
- **Open: idle memory after first use.** ggml keeps ~80 MB of Metal state and ~70 MB of other allocations for the life of the process, so the app idles at ~200 MB after its first dictation instead of the 80 MB target. Options: (a) accept it and change the target; (b) run whisper in an XPC helper that exits when idle (back to ~48 MB, costs a process launch + model load per first dictation, more code and signing work); (c) wait for upstream ggml to release Metal state. **Decision 2026-11-22 (owner): (a), accept ~200 MB.** Revisit with (b) if users report memory concerns.

### ADR-17: Stage 1 recording decisions (2026-11-22)

- **Problem:** no feedback when the mic was live, no mic choice, no warning when nothing was heard, and a 30-minute recording ended with no warning.
- **Recording limit.** Options: keep 30 min; 20 min like the Wispr-style reference; let the user choose. Measured (Phase 9): 30 min of audio took 47 s to transcribe with Small and peaked at 969 MB. **Choice:** the user chooses 5/10/20/30 min, **default 20**, hard cap 30 (`AudioRecorder.maxSamples`). Warnings at 1 min left and a 10 s countdown (`RecordingMonitor`). At the limit everything recorded is transcribed; nothing is dropped. Downside: a 25-minute monologue now needs a setting change. Migration: none (new default only).
- **Microphone choice.** The Core Audio device UID is stored (`microphoneUID`, "" = system default) and set on the input unit (`kAudioOutputUnitProperty_CurrentDevice`) before the format is read, so each device's own rate and channels are used. A fresh `AVAudioEngine` per recording, because an engine once pinned to a device stops following the default. If the chosen mic is missing at start, or vanishes mid-recording (configuration change), the system default is used and the pill says so. Rejected: an `AVCaptureSession` path (a second audio stack).
- **Sounds.** macOS system sounds (Tink start, Pop stop) via `NSSound`: no bundled or downloaded audio. The start sound plays on the first audio buffer, i.e. once the mic is really live (measured 190–240 ms after the shortcut). The stop sound plays only if a start sound did.
- **No-speech warning and gate.** Speech = at least 0.25 s of chunks at ≥ -45 dBFS, ignoring the first 0.3 s (the start sound). Warned only before any speech, so pauses never warn. Exact-zero audio is reported as "no signal" (muted or virtual device); no audio for 1.5 s as "mic stopped". The same detector now **gates transcription**: a recording with no speech isn't sent to Whisper, because near-silence produced invented text in a real test.
- **Whisper hint.** "Hello, welcome to EsyType." instead of the bare word, which cost full stops on 2 of 5 clips.

### ADR-18: Personal dictionary (Stage 2, 2026-11-22)

- **Problem:** Whisper misspells names, brands and jargon ("EZ type", "Open I"), and no mechanism let the user fix that.
- **Two mechanisms, kept separate.** (1) *Hints*: the replacement words are appended to Whisper's `initial_prompt` as one punctuated sentence ("Hello, welcome to EsyType. OpenAI, GitHub."). At most 20 words / 200 characters (the prompt is limited to ~224 tokens). Auto-detect only knows the language afterwards, so it hints "any language" and English entries; a pinned language hints "any" + that language. Measured: hints left 5/5 clips' punctuation unchanged and turned "OpenI" into "OpenAI". A hint is a nudge, never a guarantee. (2) *Replacements*: exact, deterministic, after `TextCleanup`, for the detected language (English when translating).
- **Matching:** one case-insensitive `NSRegularExpression` per dictation, built from all active rules. Spaces in a phrase match any run of whitespace. A match must not touch a letter, combining mark, digit or underscore on either side (Unicode classes, so Devanagari matras count as part of a word). Text is NFC-normalised first. Rules are ordered longest phrase first, then earlier entry; the regex takes the leftmost match and the first rule that fits there. Single pass: replaced text is never matched again. Options rejected: fuzzy matching (the brief forbids it); a per-word dictionary lookup (breaks multi-word phrases and scripts without spaces).
- **Conflicts:** same words and same language with different replacements: the earlier entry wins, the later one is marked ⚠ and ignored. A language-specific entry overrides an "any language" one for that language (by design, not a conflict). Exact duplicates are refused.
- **Storage:** `~/Library/Application Support/EsyType/dictionary.json`, versioned, written atomically, mode 0600, like the model registry. A damaged file is moved aside as `dictionary.damaged-<time>.json`, never deleted. SQLite was not needed for a list that is always loaded whole.
- **Privacy:** logs show counts only (entries loaded, replacements made). CSV is parsed as data; formula-like values are prefixed with an apostrophe on export (CSV injection) and restored on import.
- **Layers:** `PersonalDictionary`, `DictionaryEngine`, `DictionaryCSV`, `DictionaryStore` in EsyTypeCore (no UI, no Whisper); `DictionaryModel` and `DictionaryTab` in the app; `DictationController` passes the prompt to `WhisperCppEngine` and applies the replacements.
- **Downsides:** exact matching needs the user to enter what Whisper actually writes (which can vary between takes, e.g. Hindi transliterations). Migration: none (new file).

### ADR-19: Snippets and the grouped sidebar (Stage 3, 2026-11-22)

- **Problem:** users repeat the same long texts (signatures, addresses, replies), and personalisation was hidden in Settings.
- **Reuse, not copies.** The Stage 2 matcher moved to `PhraseMatcher` (exact, case-insensitive, whole words in any script, longest phrase first, one pass) and is used by both the dictionary and snippets. CSV parsing/export, the import plan (`ImportPlan<Item>`), the JSON list file (`ListFile<Item>`, atomic, 0600, damaged files set aside) and the macOS file dialogs + import preview (`CSVPanels`, `ImportPreview`) are shared too.
- **Pipeline:** Whisper → `TextCleanup` → dictionary → snippets → insert. Snippets run last, so dictionary rules can fix how Whisper spelled a trigger but never change a snippet's saved text, and a snippet's text never triggers another snippet (one pass).
- **Ambiguity:** a duplicate trigger (same words, same language) is refused when adding or editing. If a file still holds two enabled snippets with one trigger, **neither** expands and both show ⚠ — never the wrong text. (The dictionary instead lets the earlier entry win: a wrong spelling fix is minor, a wrong snippet isn't.) A language-specific snippet overrides an "any language" one for that language.
- **History** keeps the transcript before snippet expansion ("Please add my email signature."), so saved addresses and signatures aren't duplicated into it; Paste Last Transcript pastes what was typed. Logs show counts only.
- **Sidebar:** grouped `List` sections with SF Symbols; arrow keys move the selection; the last page is remembered (`mainWindowSection`). Dictation and AI & Models reuse the existing Settings forms (same preferences, no second store). Settings opens the Settings window and leaves the selection where it was. Text Cleanup shows only what exists (filler removal) with a "Soon" badge. The Dictionary tab left Settings: personalisation lives in the sidebar, Settings keeps configuration.
- **Downsides:** triggers are exact (say it the way Whisper writes it; a dictionary entry can bridge spellings). Snippet triggers aren't hinted to Whisper. Migration: none (new `snippets.json`).

### ADR-20: Text Cleanup rules (Stage 4, 2026-11-22)

- **Problem:** Whisper's output carries hesitations, restarts and spacing slips; the old cleanup was one switch for English fillers plus fixed tidying.
- **One engine, grown in place:** `TextCleanup.clean(_:options:language:)` with `CleanupOptions` (five switches, all on by default; stored under the Phase 7 filler key plus four new keys). Order: Whisper → cleanup → dictionary → snippets → insert.
- **Protection first:** links, emails, paths, `snake_case`, `name()`, `file.ext` (dot attached to a word), numbers like 3.14 and abbreviations (e.g., i.e., etc., Dr.) are swapped for placeholders, so no rule can change them, then restored.
- **Rules:** fillers (um/uh/erm as whole words, not "uh-oh"; "hmm" only when set off; the comma after a filler goes, a sentence's full stop stays). Repeats (1–5 words, immediate, only a comma between): the first copy goes only if the sentence carries on — echoes that end a sentence, triples, numbers and a list of intended doubles (very, had, that, bye…) stay. Punctuation: one space, none before marks (incl. the danda), one after , ; ! ? । before a letter and after . before a capital, " .word" moved back, doubled marks collapsed ("..." "!!" "?!" kept), line breaks kept with at most one blank line. Capitals: first letter of text, sentences and lines, only for all-lowercase words (iPhone, macOS untouched), never lowercasing; "i" → "I" in English.
- **Language:** fillers and repeats run only for English transcripts (Hindi/Marathi reduplication like "धीरे धीरे" is grammar); spacing and capitals run for all.
- **Options rejected:** an LLM or model (brief forbids; nondeterministic); a word-frequency "disfluency" model; aggressive sentence rewriting.
- **Downsides:** rules can miss unusual cases (a restart with a different word, "I think, I believe"), and a deliberate repeat that continues the sentence ("we need to, we need to act") is removed — the user can switch the rule off. Migration: none.

### ADR-21: Dictation controls and safe undo (Stage 5, 2026-11-22)

- **Modes.** Toggle and hands-free are one mode in EsyType (press to start, press or ■ to stop; it runs until stopped, cancelled or the limit). Push-to-talk unchanged. **Double-tap** of the push-to-talk key (each tap < 0.3 s, ≤ 0.4 s between release and press) latches hands-free; a double-tap stops it. Lives in `DictationMachine` (pure, tested); the first tap never opens the mic (150 ms start delay, discarded). Setting: Shortcuts ▸ "Double-tap …" (on by default). Uses the existing listen-only event tap (Input Monitoring) — no new monitoring, no private API.
- **Fn/🌐 not offered:** macOS assigns Globe to emoji/Dictation/input sources, and Fn arrives only as a modifier flag that hardware and settings change; it would need raw HID access. Right ⌥ / Right ⌘ are reliable.
- **Conflicts:** Carbon `RegisterEventHotKey` refuses only system/same-app clashes. Measured: a second process registering ⌃⌥Space got status 0 and so did EsyType; the first registrant receives the key. EsyType reports what macOS refuses and offers other presets.
- **Undo.** Never ⌘Z (it would undo whatever the app did last). Before pasting, `TextInserter` records the focused element, the UTF-16 location of the cursor, the exact typed string (incl. the added leading space) and any selected text it replaces — in memory only. Undo: same app in front → the element's text at that location still equals the typed string → select exactly that range via Accessibility (read back to verify) → set the selection to the replaced text; if the app refuses, a Delete key for that verified selection only (empty replacement only) → verify the final text. Anything else: refuse with a reason. One level, cleared on use or when a dictation is copied instead.
- **Quit:** `shutDown()` stops recording and drops the session, then frees the model.
- **Limits:** text typed *before* the dictation in the same field shifts it, so undo refuses (safe, not smart); apps without Accessibility selection (some web/Electron editors) can't undo; the default recording limit stays 20 min (ADR-17), hard cap 30.

### ADR-22: Phase 6, matching the Windows design (2026-11-22)

- **Source:** the Windows team's "EsyType Next Generation" proposal (Phases 6–11). Built now: navigation, Dictation home, pill Undo, Insights, Style, Scratchpad, onboarding steps, theme order. Not built: EsyMeet (system-audio capture, meeting detection, live chunked transcription — its own phase, needing a new macOS permission and an engine study), and the Windows-only parts (Mica/Acrylic, Ctrl shortcuts, Georgia: the Mac already bundles Instrument Serif, the font Windows substitutes).
- **Mapping:** Dashboard + Dictation → **Dictation** home; Text Cleanup → **Style**; AI & Models → Settings ▸ **Models** plus "Local · Small · Metal" under the sidebar; the old shortcut/recording page lives in Settings (Shortcuts, Recording).
- **Insights:** `InsightsLog` keeps one `DayTotal` per day (words, spoken ms, processing ms, dictations, words per app **category**) in `insights.json` (0600) — numbers only, so it survives History being off. Categories come from a fixed bundle-ID list; browsers count as Other. Time saved = words ÷ typing wpm (adjustable, 40 default) − speaking − processing, never negative. The last dictation is kept in memory only.
- **Pill:** `typed(into:)` replaces `inserted`; Undo calls the Stage 5 safe undo; shown 60 s, replaced by the next session; ✕ now dismisses any finished pill (it did nothing before).
- **Scratchpad:** `scratchpad.txt` (0600), saved on every change; dictation types into it like any app.
- **Downsides:** an undone dictation still counts in Insights; "Meetings transcribed" shows "—" until EsyMeet exists.
- **Visual design (owner's request, same day):** the Windows tokens replace the earlier EsyAI site tokens in `Brand.swift`, so every screen changes at once: light and dark palettes (`--win`, `--side`, `--panel`, `--panel-2`, `--line`, `--ink`), purple accent #6B3FD4 / #8350E8, glass tints, ok/warn/rec colours; **Georgia italic** for display (replacing Instrument Serif), the **system sans** for text (replacing Barlow, the Mac counterpart of Segoe UI), monospace for keys and timers. Custom sidebar (38 pt rows, accent-soft selection, uppercase group label, status chip) instead of the system sidebar list; cards 16 pt corners; capsule accent buttons; the pill is a theme-aware glass capsule (it was always dark). Appearance: Follow Mac (new default), Dark, Light — a segmented control in Settings ▸ General and onboarding. The bundled Barlow and Instrument Serif fonts are no longer used (left in the bundle for now; removable).
- **Dictation home, glass, window, Dock (owner's request, same day):** "Welcome back, ‹first name›", a dark hero card with a looping waveform (`SpeakingWave`, TimelineView, still under Reduce Motion, bar count fits the width), a numbers card (total words, wpm, day streak from `InsightsLog.streak`, your words), and recent dictations grouped by day. Window glass: `NSVisualEffectView` behind-window blur with the theme colour at 62 % on top; cards are glass panels; both solid under Reduce Transparency. The main window opens at 1120×740, can shrink to 860×600 and grows freely (content up to 1240 pt wide). **Dock:** `LSUIElement` removed and the accessory-policy switching deleted, so EsyType always has a Dock icon while it runs (it also keeps its menu-bar icon); closing the window doesn't quit it, and clicking the Dock icon reopens it.

### ADR-23: Windows parity for Dictionary, Snippets, History, Style, Scratchpad (2026-11-23)

- **Pipeline:** Whisper → Clean (`TextCleanup`) → **Style** for the target app (`StyleEngine`, English only) → Dictionary (+ built-in product names) → Snippets (whole dictation first, then anywhere; {date}/{time}/{day} filled at use) → insert. History saves the pre-snippet text as "not inserted", then marks it inserted after a good paste.
- **Style:** six presets built from four rules (spoken forms, one-meaning contractions, stock phrases, filler adverbs) and a full-stop rule; per-app rules by bundle ID with the Windows defaults (mail/documents professional, chat casual); settings as JSON in preferences. Tests reproduce the Windows page's example sentence exactly in every style.
- **Dictionary:** `kind` word/correction (old entries decode as corrections); a word also matches its camel-case split ("esy type"). `BuiltInNames` (29 names, off-list everyday words) applied only when switched on, user entries win. Hints to Whisper now **off by default** (Windows decision); the built-in "EsyType" prompt sentence stays.
- **Formats:** CSV import accepts the Windows column names (aliases), JSON import/export for dictionary and snippets, history CSV/JSON export; exports go to Downloads with a unique name. Snippet limit 4,000 characters; "anywhere" needs ≥ 2 words.
- **Storage changes (migrated in place):** `history.sqlite` gains `inserted` (old rows = 1); `notes.json` replaces `scratchpad.txt` (non-empty old text becomes the first note; the old file is left untouched).
- **UI:** shared `PageHero` (dismissible, per page), `SectionCard`, `PillButton`, `SearchField`, `Segmented`, `SwitchRow`, `EmptyList`; Text Cleanup page merged into Style as "Clean, before any style"; the old dictionary tab removed.

### ADR-24: The voice wave is drawn by AppKit, not SwiftUI (2026-11-23)

- **Problem:** the app lagged. History used 100 % of the main thread with the window open: a 30 fps SwiftUI wave made SwiftUI re-render (and, with an accessibility client running, rebuild) the whole page every frame, and each History row read app names from disk every time.
- **Options:** slower or fewer waves; a SwiftUI `Canvas` (still walks the whole page: 11–30 %); a nested `NSHostingView` (made the window lay out every frame: 30–40 %); a plain `NSView` drawn on a display link.
- **Choice:** `WaveView` (NSView + `CADisplayLink`, 30 fps) wrapped by `SpeakingWave`. It repaints only its own pixels, stops when EsyType isn't the active app, its window is hidden or Reduce Motion is on. App names are cached; History rows offer Copy/Edit/Delete as accessibility actions; the window's hosting view no longer measures the page (the window keeps `contentMinSize`). **Corrected 2026-11-25:** that minimum wasn't enforced. A hosting view that is the window's content view resets it to zero once on screen, so it now sits inside a plain container view.
- **Result (real app, Activity numbers from `ps`):** History 100 % → 11 %, other pages with a wave 7–11 %, EsyType in the background 0.4 %.
- **Downside:** the wave isn't SwiftUI, so SwiftUI transitions (scale) don't apply to it; it fades with its card.

### ADR-25: Type only into text, and finish before quitting (2026-11-24)

- **Problems (QA 2026-11-24):** any focused element counted as a place to type, so dictating at a web page body or a window was reported as typed, with the clipboard restored and the text nowhere (7/7). Quitting mid-transcription exited while whisper was running: SIGABRT and a lost dictation (4/4).
- **Typing:** the focused element must be a text area, or a text field or combo box whose value can be set, and not a password field (`Clipboard.acceptsText`). A "settable selection" was rejected as the test: Chrome reports one for checkboxes. Everything else is copied, as ADR-6 already did for other unsafe cases.
- **Quitting:** `applicationShouldTerminate` returns `.terminateLater`; `shutDown` drops an unfinished recording, waits for the transcription, its History entry and any model load, then frees the model and replies.
- **Downsides:** apps that take pasted text but report another role (a selected spreadsheet cell, a terminal with no accessibility) now get a copy instead of a paste. A read-only text area still counts as text. Quitting during a very long transcription waits for it (30 min of audio took 47 s in Phase 9).

### ADR-26: Dictations at a password field aren't saved to History (2026-11-25)

- **Problem:** such a dictation was never typed, but its text was kept in History (owner's decision: don't keep it).
- **Choice:** checked when recording starts and again before saving, with the target app in front: the focused element is a secure text field. If the app doesn't say what has focus (Chrome with accessibility asleep), macOS's secure keyboard input decides (`Clipboard.isPassword`). Secure input alone was rejected: Terminal can switch it on for ordinary typing, and normal dictations would silently go unsaved.
- **Unchanged:** the text is on the clipboard (marked concealed) and in memory for Paste Last until EsyType quits; Insights counts its words, not its text.
- **Downsides:** a dictation that only starts or ends at a password field isn't saved either. Web pages that fake a password box with an ordinary field can't be recognised. If an app hides its focus while something else holds secure input, that dictation isn't saved. Entries saved before this change stay.

### ADR-27: Windows handover, 25 Nov 2026 (2026-11-25)

- **Problem:** Windows 0.5.0 was built from the Mac design and added owner decisions and features the Mac lacked (handover artifact HrKkxny1vXkT52pdRhYmxS).
- **Choice:**
  - **Wave** amber, white, blue (a mid grey instead of white on light surfaces, where white would vanish). Logo and app icon unchanged.
  - **Pill:** a dark capsule in both themes: `NSVisualEffectView` behind-window blur cut to the capsule, a 68% dark tint over it, a top sheen, a thin light edge, and a shadow only outside the capsule, in a window big enough for it (680 × 148). Measured over white: text 6.0:1, bars 8.2:1.
  - **Typed pill:** Copy, Use original (only when the typed text differs from what the engine heard) and Undo. Use original removes the text the same safe way as Undo, types the engine's text, and corrects the History row. One timer at a time.
  - **Keys:** right Shift added; taps are under 400 ms; one tap of the push-to-talk key stops hands-free (a long press, or the key with another key, doesn't).
  - **Style:** Clean or Verbatim (`verbatim`, leaves the Clean switches alone); Try it runs Clean.
  - **Counts:** Dictionary and Snippet entries keep `uses` (0 in older files); snippets warn when one trigger contains another.
  - **Insights:** Code, Notes and Browser kinds; the split counts from Monday; with "Remember which app" off, new words count as Other.
  - **Privacy:** Delete All Data (History, totals, dictionary, snippets, notes); Clear History keeps the totals.
  - **Setup:** Privacy and Ready added (11 steps: Windows' ten plus Accessibility).
  - **Sounds** are off by default.
- **Kept different on the Mac:** push to talk stays **on** by default (Windows has another hold shortcut; on the Mac "off" would leave none); hiding the pill from screen sharing stays; language choice is never greyed out (every Mac model is multilingual); native controls keep macOS sizes (custom ones are at least 32 pt); History rows don't show "Clean, Professional" (it isn't stored).
- **Not started:** EsyMeet. Its findings for later: two tracks placed by capture timestamp, and `audio_ctx` = clip length + 256 frames for meeting pieces, to be re-measured on Apple Silicon.
- **Downsides:** entries saved under Documents before today stay there (Notes is now its own kind). A dictation that uses a word or snippet rewrites its small JSON file. Anyone who never touched the sound switches loses the sounds until they turn them on.
- **Migration:** none needed; older builds ignore the new fields.

### ADR-28: Repeats are removed only from a list of small words (2026-11-25)

- **Problem:** Repeated words/phrases removed anything not on a list of exceptions, so "alpha alpha bravo", "New York, New York is…" and "1 2 1 2 5" silently lost content (QA bug 1).
- **Options:** a longer list of exceptions (never complete); only whole-sentence repeats; a list of what may be removed.
- **Choice:** the last. One word: pronouns, articles, joining words and helpers. A phrase: 2–5 everyday words at the start of a sentence (after "so", "and", "well"… at most), so "If you can, you can do it" stays. The second copy goes, so the first keeps its capital. Same idea for square brackets: only known sound notes, or a transcript that is nothing else.
- **Downsides:** some real stumbles stay ("the report the report is", "big big"); a deliberate repeat made only of everyday words at the start of a sentence ("I know, I know what you mean") is still shortened. Three or more in a row always stay. "Dr.Smith" and "e.g.this" don't get a space. A sound note EsyType doesn't know is typed. A main verb after a filler keeps its comma ("The album, um, sold well" gives "The album, sold well").
- **Migration:** none.

### ADR-29: Meetings use Whisper's normal window on the Mac (EsyMeet 11.0, 2026-11-25)

- **Problem:** Windows found that a short encoder window (`audio_ctx` = clip + 256) made meeting pieces about 5× faster at almost no cost, and asked for a re-measure on Apple Silicon.
- **Measured** (M4 16 GB, Metal, 60 clips of 1.2–15.9 s, 331 s total; four macOS voices reading meeting sentences with ten product names; synthetic speech): normal vs short window, time per clip / word errors / names found of 40.
  - Base Q8: 0.114 s vs 0.079 s / 6.1 % vs 8.1 % / 28 vs 25.
  - Small Q8: 0.312 s vs 0.215 s / 4.9 % vs 6.7 % / 30 vs 28.
  - Turbo Q5: 1.354 s vs 1.272 s / 4.2 % vs 37.8 % / 35 vs 17.
  - Turbo Q8: 1.403 s vs 1.245 s / 4.2 % vs 41.3 % / 35 vs 16. With the short window Turbo returned single words, repeated the text twice or looped ("It's the end. It's the end…").
- **Options:** short window for Base/Small only; short window everywhere; normal window everywhere.
- **Choice:** normal window everywhere, with the model chosen for dictation. On the M4 even Turbo keeps up: 1.4 s for a typical 5.5 s piece is 0.25 of real time per track, and both tracks rarely speak at once. The short window saves about 0.1 s per piece on Base/Small but loses accuracy and names, and it breaks Turbo. `transcribe(shortWindow:)` stays only so the study can be rerun (`meetingWindow` test).
- **Downsides:** Turbo costs about 1.3 s per piece whatever its length, so 11.1 should cut longer pieces (up to 30 s) rather than many short ones; a slower Mac, or dictating during a busy meeting, makes meeting text lag. Synthetic speech only, no real meeting audio.
- **Migration:** none.

### ADR-30: Google Calendar connection and a local, read-only MCP server (2026-11-25)

- **Problem:** AI apps (Claude, Cursor) can't see the user's meeting context. EsyMeet has no meeting notes yet, so the only honest context today is the calendar. Connecting must not weaken dictation's privacy.
- **Calendar.** One read-only connector, Google Calendar: OAuth 2.0 authorization code with PKCE (S256) and `state`, redirect to `http://127.0.0.1:<random port>` (Google's loopback method for Desktop clients; custom URI schemes are no longer allowed). The listener binds to IPv4 loopback only, takes one sign-in, closes after the reply or 5 minutes. Scope `calendar.events.owned.readonly`, the narrowest that reads the primary calendar; if the user unticks it, nothing is kept. Tokens go to the login Keychain only. Events (next 7 days, at most 20, `primary`) are fetched when Settings ▸ Connections opens or on Refresh: **no background sync**. Titles, places, notes and names are cut to fixed lengths; HTML is stripped from notes; links only if `https`. Events stay in memory.
- **OAuth client.** A native app can't keep a secret, so EsyType ships none. A developer downloads a Desktop app client JSON from Google Cloud Console and puts it at `google-oauth-client.json` (0600) by hand; it's validated (Desktop type, client ID shape) on every page open. **2026-11-26, owner's decision: no connector that needs a file from the user.** Without a client file, Google Calendar is listed as planned and the AI-app cards are hidden; with one, or while connected (so it can always be disconnected), the full connector shows. Migration: when EsyAI has a verified Google client, ship its ID in the app and drop the file.
- **Disconnect:** after confirmation: the shared file and the Keychain item are deleted first, then Google's revoke endpoint is called (best effort). Sharing is switched off, so reconnecting needs a new opt-in. Expired or revoked grants (`invalid_grant`) delete the tokens and ask to connect again.
- **MCP options:** (a) the server signs in to Google itself (needs tokens and the network in a second process); (b) an HTTP server in the app (a listening port); (c) a stdio server that reads only a file the app writes from approved data. **Choice: (c)**, as `EsyType --mcp` (the same binary, so no new target or build step). `mcp-calendar.json` (0600) exists only while connected **and** sharing is on: written after each fetch, deleted on sharing off, disconnect, a dead grant, and — with sharing turned off — whenever the app finds no Google sign-in (at launch and on page open; QA H1). Times go out in the Mac’s time zone with its offset, so all-day dates survive (QA M2). Title and time by default; location, notes, attendees and link only with the separate "Include event details" switch — enforced again by the server. Ended events aren't returned. No file → every tool returns "isn't sharing" (fail closed).
- **Protocol:** JSON-RPC 2.0, one message per line, initialize-based MCP (2025-11-25, also 2025-06-18, 2025-03-26, 2024-11-05). Tools `list_upcoming_events` (limit 1–20) and `get_event`, annotated read-only; no resources, prompts or sampling. The 2026-07-28 spec drops initialize; its clients probe with `server/discover`, get "method not found" and fall back to initialize, which that spec allows. No tool writes, RSVPs or messages.
- **Clients:** Claude Desktop, Claude Code and Cursor launch local stdio servers (their official setup docs); Settings shows each one's configuration. ChatGPT's developer mode connects only to remote MCP servers, so it isn't offered.
- **Later sources (EsyMeet notes)** would be another file with its own switch and its own tools; nothing is built for them now.
- **Downsides:** what AI apps see is as fresh as the last time Connections was opened. Ad-hoc signed builds may make macOS ask for the Keychain item again after a rebuild. Unverified Google apps show a warning and, in Testing mode, may expire refresh tokens (Google's policy, not checked here). The MCP path in the config points at the app's location at copy time.
- **Migration:** none; all new files and preferences, off by default.

### ADR-31: Meeting capture: two tracks, a process tap, pieces cut at pauses (EsyMeet 11.1, 2026-11-26)

- **Problem:** EsyMeet needs what the user says and what the Mac plays, kept apart, on one timeline, without saving audio.
- **Options for "Others":** ScreenCaptureKit audio (needs Screen Recording permission, macOS 13); a Core Audio process tap (permission "System Audio Recording Only", macOS 14.2); a virtual audio driver (an install, kernel-adjacent).
- **Choice:** the process tap: a mono tap of the default output device that excludes EsyType (changed in 11.2 from a global tap, which also recorded sound sent to virtual devices), in a private aggregate device on that output, reopened when the default output changes. "You" reuses `AudioRecorder` (its device choice, fallback and device-change restart) with `onChunk`, which keeps nothing and has no length limit. Each track is a `MeetingTimeline`: a chunk is placed by the host time of its first sample; a gap over 50 ms is filled with silence, an overlap over 50 ms is dropped; a 1 s timer fills silence up to 1 s ago, because the tap sends nothing while the Mac is quiet. A piece ends after 0.5 s of quiet once it is 5 s long (2 s in the plan; longer pieces cost Turbo less, ADR-29), or at 30 s at its quietest 100 ms in the last 5 s. Silent pieces are dropped, so silence is never transcribed. Audio lives in memory only: at most one piece per track.
- **Downsides:** macOS 14.0–14.1 records "You" only (`recordsOthers` false). If the user denies the permission the tap sends silence, not an error, so 11.2 must warn when "Others" stays silent. "Others" is everything the Mac plays, notifications included. A device that delivers audio more than 1 s late loses the overlap (`shortcut:` comment in `MeetingCapture`). Text appears 5–30 s after it's said.
- **Migration:** none. `NSAudioCaptureUsageDescription` added to Info.plist.

### ADR-32: The EsyMeet session page (EsyMeet 11.2, 2026-11-26)

- **Problem:** start, pause and stop a meeting, see both tracks live, and share Whisper with dictation without slowing dictation down.
- **Choice:** `MeetingModel` (app, `@Observable`) owns a `MeetingCapture` while recording. Pause ends the capture and Resume starts a new one; times continue from the recorded seconds, so pauses are left out. Pieces go into one queue and are transcribed one at a time by `DictationController.transcribeMeetingPiece`, using the same loaded model. That waits while a dictation records or transcribes, so dictation comes first, and a dictation waits at most for one piece already running (≤1.4 s with Turbo). Text Cleanup and the dictionary are applied; Style, snippets, History and Insights are not. Lines are kept in time order as the two tracks finish. While recording, the menu-bar icon turns red (its VoiceOver label says so) and EsyMeet shows a red dot in the sidebar. Quitting stops the meeting and transcribes the pieces already recorded before Whisper is freed. A notice appears when "Others" is silent for 30 s (a denied permission gives silence) or can't be recorded (before macOS 14.2).
- **Downsides:** the transcript is in memory only until 11.4 (Copy is there; the page says it isn't saved). No pill during meetings: the pill belongs to dictation, so the indicator is the menu-bar icon plus macOS's own microphone and audio-recording indicators. The page doesn't scroll itself to the newest line. "Others" is everything played on the current output, notifications included.
- **Migration:** none.

### ADR-33: Echo on speakers (EsyMeet 11.3, 2026-11-26)

- **Problem:** without headphones the microphone hears what the speakers play, so the same words show up as "You" and "Others".
- **Options:** (1) Apple's voice processing (`setVoiceProcessingEnabled`) cancels echo in the audio, but it changes the microphone signal dictation also relies on, ducks other apps' sound, and I haven't checked whether it cancels sound from other apps (the meeting app); (2) a home-made echo canceller: much code and tuning; (3) compare the text after transcription.
- **Choice:** (3). `MeetingEcho.isEcho` (EsyTypeCore) calls a "You" line an echo when at least 70 % of its words (lower case, letters and digits) appear in what "Others" said from 1 s before to 1 s after it, each word counted once. `MeetingModel` checks this when a "You" line arrives and, when an "Others" line arrives, removes "You" lines that now turn out to be echoes. The page counts the lines left out and suggests headphones.
- **Downsides:** when you talk over Others on speakers, the line is kept with the echoed words in it. A short reply that repeats Others' words at the same moment ("Thursday?") is dropped. An echo can show for a few seconds until its "Others" line is transcribed.
- **Migration:** none; transcripts aren't saved yet.

### ADR-34: Past meetings (EsyMeet 11.4, 2026-11-26)

- **Problem:** keep meeting transcripts, find them again, and share them as text, without saving audio.
- **Choice:** a `meetings` table in the existing `history.sqlite` (id, created_at, title, seconds, lines as JSON). The methods live in `MeetingStore.swift` as a `HistoryStore` extension. `MeetingModel` opens its own connection and saves the transcript as soon as it has a line, after every new line, and on Pause, Stop and Quit, so a crash loses at most the piece being transcribed. Saves run one after another so a meeting gets one row. Search matches the title or any line's text (`json_each`, case-insensitive like History). The EsyMeet page lists past meetings with search, open (inline), and a menu: Copy, Copy for AI, Export as Text or Markdown (Downloads helper), Rename, Delete. Copy for AI and .txt add a header saying who "You" and "Others" are (plain text, no AI; open question 3). History's "Keep history" setting covers meetings: "Don’t keep history" saves none, and a day limit removes older meetings when EsyMeet opens. Delete All Data includes meetings; Clear History doesn't. Insights' "Meetings transcribed" counts saved meetings. A new meeting can't start while the last one is still being transcribed, so late lines can't land in the new one. Each connection waits up to 5 s for the other's write (`sqlite3_busy_timeout`), because Delete All Data clears both at once.
- **Downsides:** a full scan for search (`shortcut:` comment). Line times are the start of the piece, not of the speech, so a line can show a few seconds early. No audio means no playback. The just-finished meeting appears both on the page and in the list.
- **Migration:** `CREATE TABLE IF NOT EXISTS`; older files gain the table on launch.

### ADR-35: Meeting detection (EsyMeet 11.5, 2026-11-26)

- **Problem:** offer to transcribe when a call starts, without ever recording on its own.
- **Options:** (1) any app using the microphone: would also fire for dictation apps (Wispr Flow is installed here), Siri and voice notes; (2) watch the calendar: needs Google Calendar and misses unplanned calls; (3) a list of call apps and browsers whose processes use the microphone (`kAudioProcessPropertyIsRunningInput`, macOS 14).
- **Choice:** (3). `CallApps` (EsyTypeCore) reads Core Audio's process list and names the call apps using the microphone. A bundle ID counts when it is on the list or a helper of one ("com.google.Chrome.helper", seen on this Mac). Safari records through `com.apple.WebKit.GPU` and FaceTime calls through `com.apple.avconferenced`. `MeetingDetector` checks every 2 s and shows a small panel at the top right, "Meeting detected: <app> is using the microphone. Transcribe it with EsyMeet?" with Start and Not now, when an app starts using the microphone while no meeting is recording. The panel doesn't take the keyboard, is hidden from screen sharing like the pill (same setting), is announced to VoiceOver, and closes when the app stops using the microphone or a meeting starts. Start starts the meeting and opens EsyMeet only if it couldn't start. The switch "Ask to transcribe when a call starts" is on the EsyMeet page (on by default). Debug builds accept `-testCallApp <bundle ID>` so tests can count another process.
- **Downsides:** polling (`shortcut:` comment). Any WebKit app using the microphone shows as "Safari", and a browser counts for any page that uses the microphone, not only calls. A call app already using the microphone when EsyType opens is asked about once. The bundle IDs for FaceTime and Safari come from this Mac's process list and Apple's process names, not from a real call (not yet checked); Chrome's helper was checked with a real page.
- **Migration:** none.

### ADR-36: Waking Chrome's accessibility for insertion (2026-11-27)

- **Problem:** Chrome builds its accessibility tree only when an assistive app asks for it. Until then, asking for the focused element returns `-25212` (no value), so EsyType couldn't tell a text box from anything else and copied instead of typing (release QA bug 1).
- **Options:** (1) paste blind when Chrome doesn't answer: ⌘V can land somewhere that isn't text, and password fields can't be detected; (2) Electron's `AXManualAccessibility`: Chrome 158 ignores it (`-25205`); reading the window's tree (401 elements) doesn't wake it either; (3) VoiceOver's `AXEnhancedUserInterface` on the app: wakes Chrome about 2 s later (measured 2.01–2.04 s on fresh Chrome 158), but while it's on, window managers move the app's windows badly and big pages run slower; switching it off puts Chrome back to sleep at once.
- **Choice:** (3), only for an app that answers `-25212`, and only while you're in it. `TextInserter.focusedElement` switches it on the first time (normally at recording start, through the password check); `insert` waits up to 3 s from the switch for an answer; leaving the app switches it off. Native apps answer even with nothing focused (Safari: `AXWebArea`), so they're never switched.
- **Downsides:** if you dictate into Chrome less than about 2 s after starting, the text waits up to that long. Chrome applies Accessibility changes a few ms late, so `undoLast` waits up to 200 ms for its selection and replacement (fixed 2026-12-01). While the switch is on, a second window move or resize in a row didn't land within 3 s (measured), so window managers can misbehave on Chrome during and right after a dictation. Quitting EsyType while in Chrome leaves Chrome's switch on until Chrome quits. Electron apps (Slack, Cursor) are expected to behave the same but weren't tested.
- **Migration:** none.

### ADR-37: Built-in word lists and learning words you fix (2026-12-01)

- **Problem:** the owner asked for (1) a working "Show the list" arrow, (2) built-in lists of common words to clean, (3) a meeting prompt like Wispr Flow's, and (4) an offer to add a word to the dictionary when they fix a dictated word by hand, but only for edits that look like a correction.
- **Options for (4):** (a) send ⌘Z-style diffs to a model: no (local rules only); (b) learn every edit: would fill the dictionary with rewording; (c) after typing, watch only the dictated text for a short while, and offer a swap of 1–3 words for 1–3 words when the new words look like a name or term (a word macOS's spell checker doesn't know, a capital inside a word, or a digit).
- **Choice:** (c). `CorrectionFinder` (EsyTypeCore, tested) compares the field's text right after typing with later text, word by word, from where EsyType typed. `DictationController.watchForCorrection` reads the field once a second for up to 45 s, while the dictation is the last one and its app is in front, and decides once you stop typing for 3 s or leave the app. A fix is saved straight away as a switched-off dictionary entry with the note "Suggested from your edit" and offered in the pill ("Add “FALCON-9” to your dictionary?", Add / ✕, 10 s). Add switches it on; ✕ leaves it under **Suggestions** on the Dictionary page (Add / Dismiss). Switch: Dictionary ▸ "Suggest words you fix after dictating" (on). (1): the `DisclosureGroup` became a plain button (EsyMeet's pattern). (2): 28 more product names (only ones that aren't everyday words or phrases, so not "drop box", "quick books"); Clean ▸ "Fix common misspellings" (on, English, 74 spellings that are never real words, first-letter case kept); fillers also remove "you know", "I mean" and "like" when set off by commas. The Dictionary page shows the names and misspellings and names the fillers. (3) already existed (ADR-35); checked in Chrome here.
- **Downsides:** the field's text is read in memory for up to 45 s after each dictation (never logged; only the suggested words are saved, in dictionary.json like any entry). A suggestion is exported with the dictionary while it waits (switched off). An edit above the dictation, or text added after a fix at the very end, gives no suggestion. "It was, you know, hard" keeps a comma ("It was, hard"), as fillers already did. Spell-checker answers depend on the Mac's language settings. Windows has none of this yet.
- **Migration:** none: suggestions are ordinary entries; delete them to undo.

### ADR-38: Echo check by sound as well as words (EsyMeet QA H1, 2026-12-02)

- **Problem:** ADR-33 left out a "You" line when 70 % of its words were said by "Others" within ±1 s. It ran even when the microphone can't hear the speakers (headphones, a virtual microphone), so a reply using the other side's words was deleted and the page wrongly blamed the speakers (QA H1).
- **Options:** (1) a stricter word rule: an echo and a reply that repeats the question have the same words, so no word rule tells them apart; (2) compare speech start times: the built-in microphone's room noise often starts the "You" piece early, so the start is unreliable; (3) skip the check for headphones or virtual microphones: device types don't say what the microphone hears (speakers plus a USB microphone); (4) compare the sound: an echo's loudness rises and falls with "Others" a few ms later.
- **Choice:** (4) on top of the word rule. Each new line keeps its loudness every 20 ms (`MeetingEcho.levels`, in memory only, never saved). `MeetingEcho.soundMatch` takes the best correlation of the step-to-step loudness changes of "You" and "Others" between 0.1 s earlier and 0.3 s later. Changes, not levels, so two people talking at once don't match just because both are loud. A line is an echo when the words match and the sound match is at least 0.5. Only the number is logged. Measured on the M4: real echoes (built-in microphone, speakers at 88 %) 0.68 and 0.71; the H1 repro 0.17; a repeated reply 0.00.
- **Downsides:** a line saved before relaunch has no loudness, so it's never treated as an echo. Two synthetic voices saying the same sentence at the same moment on separate devices would match (never seen with people). In a loud room, an echo mixed with room speech scores lower and may be kept. That shows a repeated line, which is safer than losing one. The threshold comes from one Mac and one room.
- **Migration:** none: `levels` isn't part of the saved JSON.

### ADR-39: Pill and prompt glass (2026-12-03)

- **Problem:** Windows 0.7.3 lets people choose how see-through the pill and the meeting prompt are; the Mac had one fixed look.
- **Options:** (a) keep it fixed; (b) a separate setting for each; (c) one setting, `overlayGlass` (0.4–1), used as the opacity of the pill's dark tint over its blur and of the meeting prompt's card.
- **Choice:** (c), as on Windows, in Settings ▸ General with a preview. Below 70% the pill's behind-window blur fades in step (alpha = glass ÷ 0.7): the HUD blur is dark grey on its own, so thinning only the tint left the pill almost unchanged (owner's report, 0.1.2). Default and "recommended" 0.7: the pill's old 0.68 and the prompt's old 0.70–0.72, so nothing changes until someone moves it. The minimum is 40% so text never sits on nothing; below 70% the page says text can be harder to read. Reduce Transparency still makes both solid.
- **Downsides:** below 70% the pill's white text can fall under 4.5:1 over bright windows (warned, not blocked). Windows recommends 94% because it draws differently (no behind-window blur), so the two numbers don't match. The preview tints flat stripes; the real pill also blurs what's behind it.
- **Migration:** none; a missing key means 0.7.

### ADR-40: EsyMeet transcribes speech only (2026-12-04)

- **Problem:** a real 1 h meeting transcript had lines like "ʻᵕᵕᵕᵕ", "ალსაე", "ॐॐॐ" and "Welcome to EsyType. Welcome to EsyType." Reproduced offline on the M4: a piece needed only one 100 ms window above -50 dBFS, so room noise reached Whisper, which guessed a language ("nn") and wrote text in random scripts (Small wrote exactly "ʻᵕᵕᵕᵕ" for noise at about -49 dBFS). Every piece was also prompted with "Hello, welcome to EsyType.", which Turbo repeated for plain noise ("I'm going to go to EsyType.").
- **Options:** (a) whisper.cpp's `no_speech_prob`: measured useless here (about 0.0001 on noise, lower than on speech); (b) whisper.cpp's Silero VAD: a second model to download, register and verify; (c) dictation's own speech test (0.25 s at -45 dBFS) for each piece, then drop segments whose mean token log-probability is below -1 (OpenAI Whisper's logprob threshold), and prompt meeting pieces with dictionary words only.
- **Choice:** (c), for meetings only; dictation already has the speech test and keeps the starter sentence. Measured: speech -0.03 to -0.14 (also 26 dB quieter); room noise on Small -2.7 to -8.1.
- **Downsides:** noise louder than -45 dBFS that Whisper writes confidently still gets through (Small scored -0.53 on one quieter sample; Base -1.05 on a louder one, a close call). Real speech Whisper hears badly, such as Hindi on Small, can be dropped instead of garbled. Each piece's first 0.3 s doesn't count toward the speech test (dictation's start-sound grace). Languages are still guessed per piece, so short English lines can come out in another language unless Settings ▸ Language is set.
- **Migration:** none; saved meetings are unchanged.

### ADR-41: "Meeting finished?" with a countdown (2026-12-05)

- **Problem:** the owner recorded a 4-hour meeting and forgot to press Stop; EsyMeet kept transcribing the room afterwards.
- **Options:** (a) stop on its own when the call ends; (b) a reminder only; (c) ask, and end after a countdown unless you keep recording.
- **Choice:** (c). While recording, the meeting detector's 2 s check (ADR-35) also asks "Meeting finished?" when a call app stops using the microphone (once per call) or when no piece with speech (ADR-40) has been recorded for 3 minutes (asked again after another 3 quiet minutes if you keep recording). End meeting fills over the countdown and then does what Stop does; the countdown waits while the pointer is over the card. Countdown in Settings ▸ Meetings: 5, 10, 15 (default), 30 or 60 seconds, or a custom 3–600 s. "End", not "Cancel": nothing is deleted. Both meeting prompts now sit at the top centre of the screen (the screen's centre, not the area beside the Dock), under the menu bar (owner's request). The popup's view is removed when it hides, so a hidden countdown can't end the meeting (found end to end, 0.1.5). Look (owner's request, 2026-12-05, from the Windows app): both prompts are one-row pills with the recording pill's glass and buttons, "Meeting detected · Zoom" with Start transcription / Not now, and "Meeting finished?" with Stop transcription / Not finished; the countdown fills Stop transcription in the wave's amber → white → blue, stretched over the filled part so its edge stays visible on the white button. The reason (call ended or 3 quiet minutes) is in the tooltip and the VoiceOver announcement, not on the pill. The prompt window has no macOS window shadow (the pill draws its own; both made a second outline). The countdown pauses while the pointer is over the pill, read from the pointer's screen position each tick, since the panel never becomes key. Logic in `MeetingEndCheck` (EsyTypeCore, unit-tested).
- **Downsides:** a call app that lets go of the microphone while you're only muted would trigger the call-ended question. Long silent stretches (a silent screen share) get asked after 3 minutes. Someone away from the Mac can't stop a wrong countdown; it ends the meeting, which keeps the transcript so far. Paused meetings are never asked. The 3 minutes isn't a setting.
- **Migration:** none; a missing `meetingEndCountdown` means 15 s.

### ADR-42: Update check and Help & contact use the network (2026-12-10)

- **Problem:** EsyType for Windows tells people when a new version is out (0.9.0) and lets them write to EsyAI from the app (0.10.0). The Mac rule was "network only for model downloads".
- **Options:** (a) no update check, contact through Mail; (b) as on Windows: a daily read of `download/latest.json` from GitHub and a contact form posted to esyai.co.uk.
- **Choice:** (b), owner decision 10 Dec 2026. The update check is on by default with a switch in About; it reads only a version number, links are built from a fixed address, and nothing is downloaded or installed by itself. The contact message is sent only when you press Send, with the problem report only if you include it and after you have seen it.
- **Downsides:** EsyType now makes a daily request to raw.githubusercontent.com (GitHub sees the Mac's IP address) and can send a message to esyai.co.uk.
- **Migration:** none; `checkUpdates` defaults to on.

### ADR-43: The Windows 0.11.0 redesign on Mac (2026-12-10)

- **Problem:** EsyType for Windows 0.11.0 replaced violet with black and white lit by the wave (design review "EsyType, redesigned", owner-approved 9 Dec 2026). The Mac still used the Next Generation violet.
- **Options:** (a) keep violet on Mac; (b) the same tokens in `Brand`, so every page follows; (c) redraw each page.
- **Choice:** (b), then the pages the review changed: Dictation (greeting with the date, numbers in full with meters), Insights (one strip of four figures with meters, bars in blue and amber with today brightest, "Average"), History (Export menu, quiet Delete all, "Search"), the sidebar (glass selected row, wave-lit icon, glass engine capsule, 240 pt), sentence-case labels, Instrument Serif italic titles (already bundled) and a wave switch. The recording pill and the meeting prompts are unchanged.
- **Downsides:** the pill-glass and volume sliders and the segmented controls stay native macOS controls (macOS 26 already draws them as Liquid Glass); the slider fill is not the wave. `Brand.accent` now means the black/white primary, so any new violet-era code that put white text on it would be wrong (`Brand.onAccent`).
- **Migration:** none; colours and fonts only.

### ADR-44: Windows 0.14.0 kept recordings not ported (2026-12-13)

- **Problem:** EsyType for Windows 0.14.0 writes each dictation's recording to disk from transcription until its text is in History, so a crash or failure can be offered as Try again / Discard; failed meeting pieces keep their audio for Retry. The Mac never writes dictation audio to disk, and this project's rule is "never store raw audio unless the user opts in".
- **Options:** (a) keep the Mac rule and port nothing that needs kept audio; (b) port it behind an opt-in switch, off by default; (c) port it as on Windows and change the rule.
- **Choice:** (a), the owner's choice (13 Dec 2026). Windows 0.14.0's wording changes only describe kept recordings, so the Mac's own wording ("audio is never saved") stays.
- **Downsides:** a dictation whose transcription fails or that is cut off by a crash is lost, as before; the pill says so at the time.
- **Migration:** none. (b) remains possible later as its own release.

### ADR-9: Optional LLM refinement deferred to Phase 8

- Candidates (to be researched then): llama.cpp with a small instruct model (1–4B, GGUF). This would be a second runtime and a large download, so it's kept out of the MVP. The original transcript is always kept.
