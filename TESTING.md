# Testing strategy

Framework: **Swift Testing** (`import Testing`), available in the installed Command Line Tools. XCTest and XCUITest need Xcode, which isn't installed (ARCHITECTURE ADR-1). Every result is labelled **Real device**, **Simulated** (mocked hardware values) or **Unverified**.

## Hardware available

| Configuration | Status |
|---|---|
| Apple M4, 16 GB, macOS 26.5.2 (MacBook Air 15", Mac16,13) | **Real device** |
| Apple Silicon 8 GB / 24 GB / 32 GB+ | Unverified: simulated profiles only |
| Intel Macs | Unverified: universal binary builds, runtime untested. Needs a real Intel Mac or a tester. |
| macOS 14 / 15 | Unverified: needs a test machine or VM |

## Test layers

| Layer | What | How |
|---|---|---|
| Unit | Recommender, disk maths, catalogue integrity (sizes/hashes well-formed), checksum verifier, downloader state, history store (insert/search/delete/retention), text cleanup, dictation state machine, resampler | `swift test` |
| Integration | Whisper load/transcribe on fixtures (skipped if the model is absent); download from a local fixture server; SQLite migration | `swift test --filter Integration` |
| Audio pipeline | Converter output rate/format; level computation on synthetic sine/silence; 30-minute buffer cap | Unit + manual mic test |
| Shortcuts | State machine is unit-tested. Real key events are covered by a manual checklist (Carbon events can't be synthesised reliably in tests). | Manual |
| Insertion | Pasteboard snapshot/restore (unit). Per-app insertion matrix (manual, recorded in this file). | Unit + manual |
| Permissions | Status mapping logic (unit). Grant/revoke flows (manual checklist). | Mixed |
| UI | Manual checklist per screen: VoiceOver, keyboard, Reduce Motion, Reduce Transparency, light/dark | Manual (no XCUITest yet) |
| Recovery | Kill during download → resume or clean; corrupt model → rejected; mic unplugged mid-recording → graceful stop; insertion fails → clipboard + history | Integration + manual |
| Privacy | No outbound connections during dictation (Little Snitch-style check or `nettop`); log content scan | Manual + script |

**Status of these layers in 0.1.0:** unit tests exist for every Core module (47 tests). Integration tests for the engine run against installed models. **Not implemented:** UI tests (XCUITest needs Xcode), automated shortcut and permission tests, an SQLite migration test (no migrations yet), the microphone-unplug recovery test (needs hardware). These are covered by the manual checklists below or listed as open in `Documentation/FINAL_QUALITY_AUDIT.md`.

## Benchmarks (Phase 4 / 9)

Per model × language on the real device: model load time (cold/warm), first-result latency, RTF, peak RSS (`footprint`/`/usr/bin/time -l`), CPU %, energy impact (Activity Monitor, approximate), WER/CER against reference transcripts, and 30-minute recording stability.

Rules: no speed or accuracy claim in the UI or marketing without a row in this file.

## Running

- Unit tests: `Scripts/test.sh` (wraps `swift test` with the Command Line Tools paths for Swift Testing).
- App: `Scripts/build-app.sh`, then `open build/EsyType.app`; or `Scripts/install-app.sh` to build and install in Applications. Settings shows the version and build, e.g. "EsyType 0.1.0 (20261126.2144)" (Real device, 2026-11-26). To see onboarding again: `defaults delete co.uk.esyai.esytype`, or use **Welcome Guide…** in the menu.
- Layout snapshots (Debug only): `swift build && .build/arm64-apple-macosx/debug/EsyType --render-snapshots <folder>`.

## Results

**Correction (2026-11-22, after the audit):** every earlier "no faults in the unified log" result in this project, and the `privacy-check.sh` log test, ran `log show` from zsh, where `log` is a shell built-in, so they checked nothing. Rechecked with `/usr/bin/log` for the last 3 hours of the running app (see `Documentation/FINAL_QUALITY_AUDIT.md`): **no faults**. The errors are macOS framework messages: App Intents can't register an unsigned app (×243), ggml's Metal shader compiler warnings (×35), CoreAudio `-10877` (×4), audio I/O overload (×2), one AppKit layout warning. `privacy-check.sh` now uses `/usr/bin/log`.


### Phase 1 (2026-11-22)

| Check | Result | Label |
|---|---|---|
| `LevelMeter`/`LevelHistory` unit tests (3) | Pass | Real device (M4) |
| `swift build`, debug and release, arm64 + x86_64 | Pass, no warnings | Real device |
| App bundle: `lipo -archs` = `x86_64 arm64`. `codesign --verify --strict` | Pass | Real device |
| App launches, onboarding opens, no faults in unified log, no crash report | Pass. RSS 65.6 MB with onboarding open. | Real device |
| Release binary contains no snapshot/debug code | Pass (`strings` finds none) | Real device |
| Layout of every screen and all 6 overlay states (offscreen, material fallback) | Pass. Images in `Documentation/screenshots/phase1/` | Real device, offscreen render |
| Liquid Glass appearance on macOS 26 | **Not checked**: can't be captured offscreen | Unverified |
| macOS 14/15 material path on a real 14/15 system | Not checked | Unverified |
| Intel (x86_64 slice) runs | Not checked: no Intel Mac | Unverified |

### Phase 2 (2026-11-22)

| Check | Result | Label |
|---|---|---|
| `DiskSpace` reserve and shortfall maths (2 tests, exact byte boundaries) | Pass | Real device (M4) |
| `Recommender` table (14 profiles: 8/16/18/24/32/64 GB Apple Silicon, Intel, benchmark thresholds) | Pass | **Simulated** profiles |
| Disk fallback to a smaller model, exact shortfall when nothing fits, Rosetta/Intel warnings | Pass | Simulated |
| `ModelCatalog` bytes and SHA-256 match `MODEL_REGISTRY.md` | Pass | Real device |
| `HardwareDetector` on this Mac (arm64): Apple Silicon, not translated, memory and disk read | Pass | Real device |
| `HardwareDetector` as x86_64 under Rosetta: translated and Apple Silicon both true | Pass (`arch -x86_64` on the test bundle; `sysctl.proc_translated` = 1) | Real device, Rosetta |
| Intel hardware detection | Not checked: no Intel Mac | Unverified |
| Onboarding shows Apple M4 · 16 GB · Whisper Small Q8_0 | Pass, `Documentation/screenshots/phase2/` | Real device, offscreen render |
| Release app rebuilt (universal, `codesign --verify --strict`), launches with no faults or crash report | Pass. RSS 46 MB | Real device |

Run the x86_64 tests under Rosetta: `swift build --build-tests --arch x86_64 -Xswiftc -F -Xswiftc /Library/Developer/CommandLineTools/Library/Developer/Frameworks`, then run `swiftpm-testing-helper` with `arch -x86_64` (the arm64 helper can't load an x86_64 bundle).

### Phase 3 (2026-11-22)

| Check | Result | Label |
|---|---|---|
| Download from a file:// fixture: verified, installed, `registry.json` written, `.part` removed, progress reaches 100 % | Pass | Real device (local file) |
| Corrupt file (wrong SHA-256) and oversized file: rejected, deleted, nothing installed | Pass | Real device (local file) |
| Stale partial file + server ignoring Range: starts over and installs correctly | Pass | Real device (local file) |
| Resume: partial file of 120,000 bytes sends `Range: bytes=120000-`, a 206 is appended, result verifies | Pass | **Simulated** HTTP (URLProtocol stub) |
| Retry: 2 dropped connections then success; 3 drops then gives up after 3 attempts | Pass | Simulated HTTP |
| Duplicate guard: a second download or a remove during a download is refused; cancelling releases the guard | Pass | Simulated HTTP |
| Remove deletes only that model's file; the rest of the folder stays | Pass | Real device (temp folder) |
| All 22 tests, run twice | Pass | Real device |
| Models page and download step layouts | Pass, `Documentation/screenshots/phase3/` | Real device, offscreen render |
| Release app rebuilt, launches with no faults; snapshot mode creates no files in Application Support | Pass. RSS 47 MB | Real device |
| Real download from Hugging Face, then verify and install | **Not run**: needs your OK (81.8 MB or more) | Unverified |
| Not-enough-disk refusal inside `ModelStore` | Not unit-tested (the maths is, in `DiskSpace`) | Unverified |

**Phase 3 manual check:** Open EsyType… ▸ Models ▸ Download on Whisper Base. Watch the progress, click Cancel halfway, then Download again: it should carry on from where it stopped, show "Verifying…", then "Installed". Remove… asks first and frees the space.

### Phase 4 (2026-11-22)

Benchmark: `ESYTYPE_BENCH_MODEL=<id> Scripts/test.sh --filter benchmark`, one model per process. Clip: `jfk.wav`, 11.0 s English. Metal GPU on, whisper.cpp default threads (4), greedy decoding. "Warm" is the median of 3 runs after the first. Peak memory is the process's peak physical footprint (`task_vm_info`), which includes the test harness and Metal buffers. Load times are with the file already in the disk cache (just downloaded); a cold load after a reboot is not measured.

| Model | File | Load | First result | Warm | RTF (warm) | Peak memory | English text | Label |
|---|---|---|---|---|---|---|---|---|
| Base Q8_0 | 81.8 MB | 0.11 s | 0.18 s | 0.16 s | 0.015 | 250 MB | Correct | Real device (M4, 16 GB) |
| Small Q8_0 | 264.5 MB | 0.14 s | 0.51 s | 0.49 s | 0.045 | 504 MB | Correct | Real device |
| Turbo Q5_0 | 574.0 MB | 0.27 s | 2.25 s | 2.25 s | 0.205 | 809 MB | Correct | Real device |
| Turbo Q8_0 | 874.2 MB | 0.28 s | 2.18 s | 2.17 s | 0.197 | 1,131 MB | Correct | Real device |

| Check | Result | Label |
|---|---|---|
| Real download of all 4 models from Hugging Face via `ModelStore`, SHA-256 verified, `registry.json` written | Pass, 45 s total | Real device, real network |
| Real-network resume: Turbo Q8_0 cancelled at 74,096,804 bytes, then completed and verified | Pass | Real device, real network |
| `transcribesEnglish` for all 4 models: language detected as `en`, text contains "ask not what your country can do for you" | Pass | Real device |
| Same test, x86_64 build under Rosetta | Pass (11.3 s for all 4) | Real device, Rosetta (not a real Intel Mac) |
| A non-model file is rejected (`cannotLoadModel`) | Pass | Real device |
| whisper.cpp output silenced: no progress, segment text or log lines printed | Set in code (`print_*` = false, `whisper_log_set` no-op) | Real device (no stderr output seen in test runs) |
| Hindi, Marathi accuracy | **Not run: needs clips with reference text** | Unverified |
| Real Intel Mac, CPU-only speed | Not run | Unverified |

### Phase 5 (2026-11-22)

| Check | Result | Label |
|---|---|---|
| `DictationMachine` rules (7 tests) | Pass | Real device |
| Converter: 48 kHz mono, 44.1 kHz stereo, 16 kHz in two chunks → 32,000 ± 16 samples, sine RMS preserved | Pass | Real device (synthetic audio) |
| Bug found and fixed: `AVAudioConverter` takes at most 4,096 frames per request and **silently dropped the rest** of larger tap buffers (7–15 % of audio lost). The input is now fed in slices. | Fixed, covered by the converter test | Real device |
| Silence detection finds 0.5 s of speech inside 10 minutes of hiss | Pass | Real device (synthetic) |
| All 36 tests | Pass | Real device |
| App bundle embeds `whisper.framework` (19 MB app), deep signature valid, launches, framework loaded, no faults, ⌃⌥Space registered | Pass. RSS 48 MB before the first dictation | Real device |
| Ad-hoc build first crashed at launch: library validation refused the ad-hoc framework. Fixed by a dev-only entitlement (ADR-13). | Fixed | Real device |
| Real microphone, shortcuts, overlay levels, transcription in the app | **Not checked: needs you** | Unverified |

**End-to-end on the real app (2026-11-22, reported by the owner):** after re-allowing permissions on the installed 0.1.0 build, hold-to-talk dictation typed into the app. **Real device.** Not yet reported: hands-free, Esc, the 20-app matrix, Hindi/Marathi.

**Phase 5 manual checklist (please run):**

1. Menu bar ▸ Start/Stop Dictation (or ⌃⌥Space): the pill shows "Hands-free" with moving bars and a timer. Say a sentence, press ⌃⌥Space again (or ■). Expect "Copied", then ⌘V pastes your sentence.
2. In Settings ▸ Permissions, allow Input Monitoring, then come back to EsyType. Hold Right ⌥, speak, release: same result.
3. Tap Right ⌥ quickly, and type ⌥E / ⌥←: no pill, no orange microphone dot.
4. Start dictating and press Esc (or ✕): the pill closes and nothing is copied.
5. Start, say nothing for 3 s, stop: "No speech detected".
6. Unplug or switch the microphone (e.g. AirPods) mid-dictation: it stops and transcribes what it had.
7. While "Transcribing…", pressing the shortcut again does nothing.

### Phase 6 (2026-11-22)

| Check | Result | Label |
|---|---|---|
| Clipboard snapshot restores 2 items with 3 types; an empty clipboard stays empty; transcript is marked concealed/transient | Pass | Real device (private pasteboard) |
| ⌘V key found on the British layout | Pass (kVK_ANSI_V) | Real device |
| All 39 tests | Pass | Real device |
| App rebuilt, launches, ⌃⌥Space and ⌃⌘V registered with no conflict, no faults | Pass. RSS 48 MB | Real device |
| Pasting into real apps | **Not checked**: this session isn't allowed to control apps | Unverified |

**App compatibility matrix (please fill in).** For each app: click in a text field, dictate one sentence, and note what happened. "Inserted" = the text appeared and your previous clipboard came back (⌘V afterwards pastes what you had before). "Copied" = the pill said Copied.

| App | Result (Inserted / Copied / Failed) | Clipboard restored? | Notes |
|---|---|---|---|
| TextEdit | | | |
| Notes | | | |
| Mail (compose) | | | |
| Messages | | | |
| Pages | | | |
| Safari (a web text box) | | | |
| Chrome (a web text box) | | | |
| Chrome address bar | | | |
| Slack | | | |
| WhatsApp | | | |
| VS Code (editor) | | | |
| Terminal | | | |
| Microsoft Word | | | |
| Notion | | | |
| Finder (rename a file) | | | |
| Spotlight | | | |
| System Settings search | | | |
| A password field (any) | Should be Copied | | Must never type into it |
| EsyType's own Try it box | | | |
| Switch apps during "Transcribing…" | Should be Copied | | |

### Phase 7 (2026-11-22)

| Check | Result | Label |
|---|---|---|
| `HistoryStore`: newest first, case-insensitive search, Devanagari search, SQL characters (`%`, `'`, `;`) treated as text, limit | Pass | Real device |
| Delete one, delete all, retention (delete older than 30 days) | Pass | Real device |
| History file is 0600 and survives reopening; the app's real `history.sqlite`, `-wal`, `-shm` are all `-rw-------` | Pass | Real device |
| `TextCleanup` (9 cases: markers, fillers on/off, "umbrella"/"hummus" untouched, Hindi untouched) | Pass | Real device |
| whisper.cpp language list (≥ 99, includes hi and mr) | Pass | Real device |
| All 44 tests | Pass | Real device |
| Settings and History layouts | Pass, `Documentation/screenshots/phase7/` | Real device, offscreen render |
| Snapshot mode uses a throwaway history file, never the user's | Pass | Real device |
| Release app rebuilt, launches, no faults | Pass. RSS 48 MB | Real device |
| Open at login, shortcut changes, language/translate in real dictation | **Not checked: needs you** | Unverified |

**Phase 7 manual checklist (please run):**

1. Dictate twice. Open EsyType… ▸ History: both appear, newest first, with the app name. Search finds a word from one of them.
2. Copy and Delete on a row work. Clear All… asks first.
3. Settings ▸ History & Privacy ▸ Keep history: Don't keep history. Dictate: nothing new appears.
4. Settings ▸ Shortcuts: switch hands-free to ⌃⇧Space. ⌃⇧Space now works and ⌃⌥Space doesn't. The Home page shows the new shortcut.
5. Settings ▸ Speech ▸ Language: Hindi. Dictate in Hindi: Devanagari text. Then turn on Translate to English: English text.
6. Settings ▸ General ▸ Open at login: on. Log out and in: EsyType is in the menu bar. (Ad-hoc builds may need re-approving in System Settings ▸ General ▸ Login Items.)

### Phase 9 (2026-11-22)

Benchmarks: `ESYTYPE_BENCH_MODEL=<id> Scripts/test.sh --filter benchmark` (add `ESYTYPE_CPU=1` for CPU only, `ESYTYPE_THREADS=n`). Clip: `jfk.wav` 11 s; "3 s" is its first 3 seconds. Median of 3 warm runs. Memory is the process's physical footprint. Label: **Real device (M4, 16 GB)**.

| Model | Backend | Load | 11 s clip | 3 s clip | RTF | Peak | After unload |
|---|---|---|---|---|---|---|---|
| Base Q8_0 | Metal | 0.11–0.17 s | 0.16 s | 0.13 s | 0.015 | 253 MB | 140 MB |
| Small Q8_0 | Metal | 0.21–0.23 s | 0.49 s | 0.42 s | 0.045 | 505 MB | 158 MB |
| Turbo Q5_0 | Metal | 0.61 s | 2.26 s | 2.22 s | 0.206 | 810 MB | 183 MB |
| Turbo Q8_0 | Metal | 0.78 s | 2.17 s | 2.11 s | 0.197 | 1,132 MB | 204 MB |
| Base Q8_0 | CPU, 4 threads | 0.12 s | 2.25 s | 2.29 s | 0.204 | 260 MB | 69 MB |
| Base Q8_0 | CPU, 10 threads | 0.09 s | 1.82 s | 1.88 s | 0.165 | | |
| Small Q8_0 | CPU, 4 threads | 0.22 s | 10.15 s | 10.46 s | 0.923 | 510 MB | 73 MB |
| Small Q8_0 | Metal, 8 threads | | 0.56 s | 0.46 s | 0.051 | | |

Findings: a 3 s clip costs almost as much as 11 s (whisper always encodes a 30 s window). CPU-only is 5–20× slower than Metal, which supports Base as the Intel default. CPU on an Intel Mac will be slower than CPU on the M4 (unverified).

| Check | Result | Label |
|---|---|---|
| 30 min of audio (163 × jfk.wav) in one call, Small, Metal | 47 s, 163/163 found, peak 969 MB | Real device |
| Load/unload Small 4 times (Metal) | After each unload: 156, 162, 163, 165 MB, no growth beyond ~3 MB/cycle | Real device |
| Same on CPU | 72, 78, 82, 82 MB | Real device |
| `malloc_zone_pressure_relief` after unload | No effect (the memory isn't free memory waiting to be returned) | Real device |
| App idle before any dictation | RSS 48 MB, CPU 0.0 % | Real device |
| App idle after dictation + unload | Expected ~200 MB from the measurements above. **Above the 80 MB target.** | Inferred, not measured in the app |
| `Scripts/privacy-check.sh` against the running app | 6/6 pass | Real device |
| Contrast (WCAG) of status text on the canvas, light / dark | Warning 5.7 / 14.4:1, success 5.1 / 10.1:1 (were 1.4 and 2.1:1 in light mode) | Calculated |
| All 47 tests | Pass | Real device |

**Phase 1 manual checklist (please run on the real app):**

1. First launch shows onboarding. Microphone **Allow** shows the system prompt and the row turns green.
2. Accessibility **Open System Settings** opens the right pane. Switching EsyType on turns the row green within about 1 s. (Ad-hoc builds lose this grant after every rebuild. Since 2026-11-22, local builds are signed with the self-signed "EsyType Dev" certificate, whose designated requirement is `certificate leaf = H"cf30bd40…"`, so grants persist across rebuilds. Unverified until the next rebuild after permissions are allowed.)
3. Menu bar ▸ **Preview Recording Overlay**: the pill appears bottom-centre above the Dock on the screen with the pointer, and doesn't take focus from the app you're typing in. ■ jumps to Transcribing. ✕ closes it.
4. Settings ▸ General ▸ Appearance: Light/Dark/System switches every open window.
5. VoiceOver (⌘F5): onboarding steps read their titles and buttons. The overlay announces "Recording", "Transcribing", "Inserted".
6. Accessibility settings ▸ Display: Reduce Motion (static bars, no pulse) and Reduce Transparency (opaque pill).
7. Keyboard only: Tab moves through onboarding buttons, Return triggers Get started and Finish.

## Real-Mac end-to-end test (2026-11-22)

See `Documentation/REAL_MAC_END_TO_END_TEST_REPORT.md`. Real app, real microphone, synthetic voice (macOS `say` through the speakers), and synthetic HID key events. Results: TextEdit insertion 5/5 in a row, Notes 1/1, Safari 1/1, hold and toggle shortcuts PASS. Two fixed bugs: crash on Quit with a model loaded, and missing space between dictations. Labelled Real device (synthetic voice).

## Stage 1: recording and microphone (2026-11-22)

See `Documentation/STAGE_1_TEST_REPORT.md`. Unit: `RecordingMonitorTests` (6, Simulated levels), `microphoneCheckVerdicts` (Simulated), `recordingSoundsExistOnThisMac` and `listsThisMacsMicrophones` (Real device), `resolvesTheChosenMicrophoneOrFallsBack` (Simulated). 60/60 pass. Real app runs (macOS `say` through the speakers into the real microphone, synthetic HID shortcuts): sounds, warnings, device choice, fallback, default switch, 20 s and 75 s limits, TextEdit and Safari insertion. Not tested: physical unplugging, Bluetooth and USB mics (none attached), iPhone mic, audible check of the sounds.

## Stage 2: personal dictionary (2026-11-22)

See `Documentation/STAGE_2_TEST_REPORT.md`. Unit (Simulated input): 17 dictionary/engine/CSV/store tests, 78/78 total pass. Real device: entry added through the real Settings sheet (Accessibility-driven), English and Hindi replacements in real TextEdit dictation, persistence across a restart, CSV round trip of the real saved dictionary file. Not tested through the UI: CSV import/export file dialogs.


## Stage 3: snippets and sidebar (2026-11-22)

See `Documentation/STAGE_3_TEST_REPORT.md`. Unit (Simulated input): 12 snippet tests; 90/90 total pass. Real device: every sidebar item selected in the real app; a snippet created and edited through the real sheets; its multi-line Hindi text typed into TextEdit and Apple Notes; still expanding after a restart; history keeps the unexpanded sentence. Not tested through the UI: snippet CSV file dialogs.

## Stage 4: Text Cleanup (2026-11-22)

See `Documentation/STAGE_4_TEST_REPORT.md`. Unit (Simulated input): 8 cleanup test groups (each rule, what it must not touch, protected text, all switches off), 97/97 pass. Real device: the Text Cleanup screen and its live preview in the real app; dictation into TextEdit with the repeat rules off and on; Hindi reduplication kept; dictionary and snippets still applied after cleanup.

## Stage 5: dictation controls and undo (2026-11-22)

See `Documentation/STAGE_5_TEST_REPORT.md`. Unit (Simulated events): 4 new `DictationMachine` tests (double-tap start/stop, slow taps, setting off, repeated/mixed shortcuts, taps while transcribing); 101/101 pass. Real device (HID key events, `say` into the mic): push-to-talk, toggle, double-tap; live pill read through Accessibility; Esc; default-input switch mid-recording; undo in TextEdit ×3 and Notes; a real shortcut clash with a second process.

## Phase 6: Windows design parity (2026-11-22)

See `Documentation/PHASE_6_TEST_REPORT.md`. Unit (Simulated): 4 Insights tests; 105/105 pass. Real device: sidebar read through Accessibility; dictation into TextEdit → pill "Typed into TextEdit · Undo" → Undo button restored the document; Dictation home and Insights figures updated; `insights.json` numbers only; Scratchpad dictation saved (0600). Onboarding steps and pill by offscreen render.

## Windows parity pages (2026-11-23)

See `Documentation/PARITY_PAGES_TEST_REPORT.md`. Unit (Simulated): Style (Windows example in every style, careful matching, full stop, per-app), dictionary words/built-ins/hints/old-entry decoding, CSV/JSON parity, snippet modes and placeholders, history upgrade of an old-format file, notes migration; 122/122 pass. Real device: all five pages opened; Professional style applied in real TextEdit dictation.

## Lag fix, Settings window, banner switch, icon (2026-11-23)

Real device: CPU of EsyType (`ps`, window open, each page for 5 s) before → after: History 100 % → 11 %; Dictation 18 % → 8–10 %; other banner pages 7–11 %; Insights 0 %; background 0.4 %. Banner switch on History: off removes the banner and leaves the switch next to the title, on restores it (preference restored afterwards). Settings opens at 1080 × 780 with the sidebar; Recording section read back through accessibility. 122/122 unit tests. Not verified by eye: the fold animation itself (no screen recording permission).
Settings panel (real device): Settings in the sidebar and ⌘, open it inside the main window (still one window, 1120 × 740); a real click outside the panel closes it; Esc closes it.

## QA bugs 1–3 fixed (2026-11-24)

Unit: `onlyTextFocusAcceptsText` (Simulated; roles as reported by Safari, Chrome, Terminal, Finder, EsyType); 123/123 pass. Real app, isolated data, **SIMULATED audio** (virtual loopback), synthetic events:

| Check | Before | After |
|---|---|---|
| Nothing takes text (Safari ×3, Chrome ×2, Finder) | "Typed" (Safari 3/3) | "Copied", text on the clipboard, History "not inserted", 6/6 |
| Quit while transcribing | SIGABRT 4/4, dictation lost | `exit(0)` 4/4, typed and in History 4/4 |
| Quit during model load, recording, after Esc mid-decode, idle | not tested (idle passed) | `exit(0)` 4/4, microphone released |
| Scratchpad, new note, default window: type 10 letters at 100, 15 and 0 ms per key | 1 letter kept | 15/15 complete |
| Scratchpad: two dictations, no click between | second lost 4/4 | both kept 3/3; narrow (860) layout keeps typing too |
| Still typed: TextEdit, Notes ×2, Safari text area, contenteditable and address bar, Chrome text area and contenteditable | | pass |

Undo in a Safari contenteditable refuses ("edited or moved"); not compared with the old build. Not tested: Electron apps, spreadsheet cells, Word, a human voice.

## QA bugs 4–6 fixed (2026-11-25)

Unit: `leavesOutPrivateAggregates` (Real device; makes a private Core Audio device; fails without the fix); 124/124 pass. Real app, isolated data:

| Check | Before | After |
|---|---|---|
| Drag the window corner inwards | 501 × 301, 401 × 251 ×2 | 860 × 600, 4/4; nothing clipped on 6 pages or in Settings at that size |
| Microphone list after and during recording | internal device shown 2/2 | not shown 4/4; the other four entries unchanged |
| Page behind Settings | reachable and pressable | 0 of its checked elements exposed; all 8 sections still work; Esc, outside click, ⌘, and the close action work |
| Keyboard in Settings | Tab could leave the panel | focus starts in the panel ("Settings sections"), Tab stays in it; typing in Your name works |
| CPU per page (`ps`) | 7–11 % | 6–9 %, background 0.3–0.4 % |

A first version disabled the page without moving focus, so Tab went nowhere; found and fixed here. Not tested: VoiceOver itself, Full Keyboard Access. Tab reaches only the first text field in General, in the build without this change too.

## QA bugs 7, 11, 12, 13 fixed (2026-11-25)

Unit (Simulated): `countsReadNaturally`, `aBrokenJSONFileIsReportedAsJSON`; 126/126 pass. Real app, isolated data:

| Bug | Check | Result |
|---|---|---|
| 7 | Switch model in Settings, close it, read the sidebar, no page change | Right 6/6 (was stale 3/3) |
| 11 | "1 word", "1 dictation", "1 snippet", "1 active day"; import preview "Already there (skipped)", "Replace the existing entry…" / "the 2 existing entries…" | Pass on History, Insights, Scratchpad, Dictation, Dictionary, Snippets |
| 12 | Malformed .json in Dictionary and Snippets | "The file isn't a JSON list of entries." CSV, JSON, and JSON saved as .txt still import |
| 13 | Undo in the menu: at launch, after a dictation, after undoing it | Off, on, off |

Once, Esc didn't reach Settings in a script that didn't check the app was in front; 17/17 closed when it did.

## QA bugs 9, 14, 16, 17 fixed (2026-11-25)

Unit: additions to `microphoneCheckVerdicts`, `spaced…` and the notes migration test (Simulated); 126/126 pass. Real app, isolated data:

| Bug | Check | Result |
|---|---|---|
| 9 | Short sound at -37 dBFS / speech / digital silence (SIMULATED audio) | "No speech heard" 1/1 (two longer ones at -38 dBFS passed as a voice) / "Working" 3/3 / "Silent signal" |
| 14 | Unlabelled controls: 7 pages, 5 Settings sections, onboarding names, Dictionary editor, History editor | 0 |
| 16 | 8 cursor positions in TextEdit, Safari text area, consecutive dictations; undo | Right every time; undo restores the original text |
| 17 | Several New notes, then relaunch | At most one blank row on screen, none saved, none after a relaunch |

Corrections to the QA report: in bug 14 the editors' Language pop-ups did have a name (their title element); only plain fields lacked one. Not tested: VoiceOver itself, a steadily noisy room in the microphone test (it can still read as speech).

## QA bug 10 fixed (2026-11-25)

No new unit test (a dialog in the app target); 126/126 pass. Real app, isolated data: the row's Delete action and its mouse button both ask, showing the first 80 characters; Cancel and Esc keep the entry; Delete removes only that entry, also after cancelling another. Delete all, Edit and Copy unchanged.

## QA bug 8 fixed: light-theme captions (2026-11-25)

`inkTertiary` in the light theme is 62 % ink, up from 56 %. Rendered 12 pt text, measured in sRGB (Real device, offscreen render; an opaque control reads its expected 5.18:1):

| Surface | Before | After (light) | Dark, unchanged |
|---|---|---|---|
| Canvas | 4.24 | 5.18 | 6.09 |
| Raised | 4.08 | 4.94 | 5.82 |
| Selected row | 4.05 | 4.91 | 5.80 |
| Accent-soft on raised | 3.90 | 4.72 | 5.34 |

Glass over a wallpaper can't be measured this way. **Don't measure contrast from `--render-snapshots` PNGs:** that capture lightens every colour (an opaque 5.18:1 grey reads 3.94:1). No unit test: the colours are in the app target. 126/126 pass.

## QA bug 15 fixed: password fields (2026-11-25)

Unit (Simulated): `passwordFieldsAreRecognised`; 127/127 pass. Real app, isolated data, SIMULATED audio. "Saved" means a History row:

| Case | Expected and seen |
|---|---|
| Safari password field ×3 | Copied, not saved |
| Safari: plain field to password field while recording, and the reverse | Not saved |
| Safari password field, then switching to TextEdit | Not saved |
| TextEdit, then switching to a password field | Saved (an ordinary dictation) |
| Chrome with accessibility asleep: password ×3 / plain field ×2 | Not saved / saved |
| TextEdit, Safari plain field | Typed and saved |
| Paste Last afterwards | Still works; from memory |
| Traces of the test phrases | None in the database, its WAL, the JSON files or the log |

Not tested: native password fields, other browsers, Terminal with Secure Keyboard Entry, without Accessibility permission.

## Windows handover (ADR-27), 2026-11-25

Unit (Simulated): use counts, snippet clashes, one-tap stop, app kinds; **129/129 pass**. Real app on isolated data, SIMULATED audio (loopback):

| Check | Result |
|---|---|
| Use original: "I think we should start." becomes "Um, I think, I think we should start."; History row corrected; button gone afterwards; Undo still works | PASS |
| Use original hidden when nothing was changed; Copy copies and says Copied | PASS |
| Two dictations: typed pill stays 60 s after the second (was 5 s) | PASS |
| Double-tap starts, one tap stops and types; also after the shortcut | PASS |
| EsyType hidden: pill shows, main window stays hidden | PASS |
| Verbatim typed "Um, I think, I think…" and disabled the Clean switches; Clean restored | PASS |
| Try it: "Um, I I think the the report is ready ,ok" shows "I think the report is ready, ok" | PASS |
| Engine line opens Models; Privacy settings opens History & Privacy; "Delete all 8 dictations?" | PASS |
| Delete All Data on a copy of the real data: Cancel kept all; Clear History kept totals; then everything 0, models kept; real data untouched | PASS |
| Full screen TextEdit: hold 58/58, hands-free 60/60, real Stop and Undo clicks 78/78 in front | PASS |
| Clicks outside the capsule reach the window below (10 of 10) | PASS |
| Pill screenshots over white, black and colour: text 6.0:1 or better, bars 8.2:1 or better, shadow fades out | PASS |
| New setup steps | Offscreen render only |

Not tested: right Shift by hand, a human voice, hearing the sounds, VoiceOver, other full-screen apps with the new pill.

## Text Cleanup fixes (ADR-28), 2026-11-25

Unit (Simulated): `neverLosesContent` (40 sentences, each also cleaned twice), `cleansWhatItShould` (17), `eachRuleAloneKeepsCapitalsAndSpaces`; **132/132 pass**. QA cases rerun on the new code: 259 of 269 pass, 73 of them new cases (135 of 196 before); of the other 10, two are a space after "Dr." and "e.g.", four are expectations changed on purpose (code is no longer capitalised, the stray comma is gone, three copies stay) and four are the engine's sound notes and outer spaces removed even with every rule off.
Real app, isolated data, SIMULATED audio: "The password is alpha alpha bravo." and "New York, New York is a famous song." kept whole; "Um, …", "I think, I think …" and "We should, um, leave" cleaned; very very, no no no and 555-1212-555-1212 kept; Hindi doubles kept. "Uh-oh" sometimes comes out as "Oh": the engine's own reading (no Use original offered).
Not tested: a human voice, the real microphone with this build.

## EsyMeet 11.0: engine window study (ADR-29), 2026-11-25

`ESYTYPE_BENCH_MODEL=<id> ESYTYPE_MEET_CLIPS=<dir> Scripts/test.sh --filter meetingWindow`, one model per process. Clips: 15 meeting sentences (1.2–15.9 s, 331 s in all, ten product names) read by macOS `say` with Samantha, Daniel, Karen and Rishi, 16 kHz mono, kept in the session scratchpad (not in the repo). Time is the faster of two warm runs per clip. Word errors are word-level edits against the sentence (numbers written as digits count as errors in every row). Label: **Real device (M4, 16 GB), Simulated speech**.

| Model | Window | Per clip | Total | Word errors | Names found |
|---|---|---|---|---|---|
| Base Q8_0 | normal | 0.114 s | 6.85 s | 6.08 % | 28/40 |
| Base Q8_0 | short | 0.079 s | 4.75 s | 8.14 % | 25/40 |
| Small Q8_0 | normal | 0.312 s | 18.73 s | 4.90 % | 30/40 |
| Small Q8_0 | short | 0.215 s | 12.90 s | 6.67 % | 28/40 |
| Turbo Q5_0 | normal | 1.354 s | 81.24 s | 4.22 % | 35/40 |
| Turbo Q5_0 | short | 1.272 s | 76.30 s | 37.75 % | 17/40 |
| Turbo Q8_0 | normal | 1.403 s | 84.17 s | 4.22 % | 35/40 |
| Turbo Q8_0 | short | 1.245 s | 74.71 s | 41.27 % | 16/40 |

Turbo with the short window returned single words ("the", "We"), doubled whole sentences and looped ("It's the end." ×5). Unit: `shortWindowCoversTheClip`, `countsWordErrors`; **135/135 pass**.
Not tested: a human voice, real meeting audio (cross-talk, compression, noise), long silences, a Mac other than the M4.

## Connections: Google Calendar and MCP (ADR-30), 2026-11-25

- **Unit, Simulated (20 tests, `ConnectionsTests`, all pass):** OAuth client file validation and private install; PKCE against the RFC 7636 example; the authorisation URL (read-only scope, S256, no secret); redirect parsing (state mismatch, access denied, favicon ignored); token exchange kept only when the calendar scope was granted; refresh of an expired token; `invalid_grant` forgets tokens; an early 401 refreshes once; offline, HTTP 403 and garbled replies; event decoding (cancelled and time-less skipped, all-day, HTML stripped, rooms dropped, lengths capped); the shared file holds title and time unless details are chosen (0600); MCP fails closed with no file; default output is exactly id, title, start, end, allDay; details only after opt-in, even if the file is edited by hand; ended events dropped, list bounded to 20; disconnect removes the Keychain item and shared file even when revoke fails, and the shared file even when the Keychain refuses; protocol smoke test (initialize, version fallback, initialized, ping, tools/list, tools/call, `server/discover` → -32601, unknown tool, parse error, batch, replies ignored, one line per message); **regression:** with History, notes, dictionary, snippets, insights and a .wav next to the shared file, no method or tool returns their contents or a file path; setup snippets are valid JSON and shell-quoted. Fake transport and in-memory credential store; no network, no Keychain, no live credentials.
- **Real device (M4, macOS 26.5.2):**
  - `EsyType --mcp` (debug build) answered `server/discover`, initialize, tools/list and tools/call over stdio in 0.7 s; with sharing off it returned "isn't sharing" (fail closed).
  - The loopback redirect (same code in a scratch harness): listened on `127.0.0.1:<random>` only (`lsof`), returned 404 to `/favicon.ico`, took the code from the right request, refused a wrong `state` and `access_denied`, stopped on cancel, and left no listener behind.
  - `KeychainStore` wrote, overwrote, read and deleted a throwaway item in the login Keychain.
  - Settings ▸ Connections renders in light and dark (offscreen snapshots, no client file): disabled state with its reason and Choose Client File…, five planned services with no buttons, sharing switches disabled with "Connect Google Calendar first", "What AI apps can see now: Nothing", setup tabs.
  - `Scripts/privacy-check.sh`: all checks pass, including the new network-source and sharing-file checks.
- **Unverified (needs the owner's Google OAuth client and a Google account):** a real Google sign-in, consent cancelled in the browser, the connected state with real events, Refresh, Disconnect with Google's revoke, Testing-mode refresh-token expiry, and a real Claude Desktop / Claude Code / Cursor session calling the tools. Also unchecked by hand: VoiceOver reading of the new page, keyboard order, and the disconnect confirmation (built with the same `confirmationDialog` as Delete All Data).

### Fixes for QA H1 and M2, 2026-11-26

- **Unit, Simulated (`mcpTimesKeepTheMacsTimeZone`, passes; suite 160/160):** an all-day 16 Jan event in Asia/Kolkata comes out as `2027-01-16T00:00:00+05:30` (and `2027-01-15T18:30:00Z` in UTC); `sharedAt` carries the offset.
- **Real device, isolated QA copy (fake home, no Google sign-in, sharing and details on):** a shared file with a location was deleted at launch and `--mcp` answered "isn’t sharing"; with the app running, a re-created file was deleted when Connections opened, and the page read "Nothing. AI apps get a message that EsyType isn’t sharing." `TZ=Asia/Kolkata --mcp` returned `+05:30` times.
- **Planned until a built-in client exists (Real device, 2026-11-26):** the installed app (0.1.0 (20261126.2154), no client file) lists Google Calendar under Planned with no buttons and shows no AI-app cards; the isolated QA copy with a client file placed by hand shows the Calendar card with **Connect** and the AI-app cards. Not observed: a connected calendar with its client file gone; the code keeps the card whenever connected, so Disconnect stays.
- **Not observed:** the switch turning off in the UI. The test passed `-mcpShareCalendar YES` on the command line, which outranks the saved setting, so the switch still showed on. Unverified with a real Google sign-in that was then deleted.

## EsyMeet 11.1: meeting capture (ADR-31), 2026-11-26

Unit (Simulated): `cutsAtAPauseOnlyAfterFiveSeconds`, `placesChunksByCaptureTime` (gap filled, 20 ms wobble ignored, late audio dropped), `silenceIsNeverAPiece`, `endlessSpeechIsCutAtItsQuietestMomentBefore30Seconds`; all unit tests **159/159 pass** (including another session's new ones).

Real device (M4, macOS 26.5.2), test speech from `say` (Simulated speech): a debug-only probe (`EsyType --meeting-probe <seconds> <file>`) records a meeting and writes each piece's track, time, length and level, never audio or words. "You" = the Microsoft Teams Audio loopback as microphone; "Others" = the MacBook Air speakers.

| Check | Result |
|---|---|
| 40 s run: a sentence into the loopback only, one through the speakers only, then both | PASS for placement. **Correction (11.2):** the loopback-only sentence played before the tap had started, so this run did not prove separation; the global tap did record it (see 11.2) |
| First start of "Others" | 13 s on the very first run (most likely the one-time permission prompt, allowed on screen, not by me); 0.10 s after |
| 60-minute run, one test sentence per minute on each track (speakers at 15 % speech volume) | PASS: 59 pieces on "You", 68 on "Others" (9 were other sounds the Mac played); 0 reopens; 0 samples dropped |
| Placement | the two tracks' speech starts within −0.074 to +0.093 s of each other across 59 pairs, first −0.010, last +0.018 (no drift; includes `say` start jitter); placed vs wall clock after 1 h: "You" −0.064 s, "Others" −0.017 s |
| "Others" while quiet | the tap sent nothing; 12.6 s filled with silence over the hour |
| Memory (probe, no model) | 21.7–22.4 MB every 5 minutes, no growth |

Not tested: changing the output device or Bluetooth headphones mid-meeting (reopen code untested), wired/USB devices, a denied permission, macOS before 14.2, a real call, a human voice.

## EsyMeet 11.2: session page (ADR-32), 2026-11-26

Real app (debug build, isolated data, models linked read-only), M4, macOS 26.5.2. "You" = the Microsoft Teams Audio loopback as microphone, "Others" = the speakers at 30 % speech volume; test speech from `say` (**Simulated speech**), Small Q8 model. Driven through the accessibility tree.

| Check | Result |
|---|---|
| First run: four-line dialogue | FAIL then fixed: "Others" also had the two loopback lines (the global tap records sound sent to any device). Tap limited to the current output device |
| After the fix: four-line dialogue | PASS: 4/4 lines, right track, time order (0:00 You, 0:10 Others, 0:16 You, 0:21 Others), wording correct |
| Pause, speak, Resume | PASS: the sentence spoken while paused is missing; times leave the pause out |
| Window closed during a meeting | PASS: recording carried on; reopening showed it |
| Menu-bar icon | PASS: accessibility label "EsyType, recording a meeting" while recording, "EsyType" after Stop (red tint not checked by eye) |
| Stop | PASS: "Not recording", Start again, "Not saved yet" line |
| Quit while recording, right after speech | first FAIL (last piece queued after the queue closed), then PASS: last piece transcribed 0.7 s after Stop, clean exit, no crash report |
| Dark and light theme | PASS: `Documentation/screenshots/esymeet-2026-11-26/` (test speech only) |
| Accessibility labels | timer "Recording, 38 seconds"; meters "You level" / "Others level" with a value; each line read as "0:16, You, …" |
| Unit tests | **159/159 pass** |

Not tested: real VoiceOver, dictating during a meeting, Copy, the silent-"Others" notice, macOS before 14.2, a real call, a human voice, a meeting longer than a few minutes in the app.

## EsyMeet 11.3: echo on speakers (ADR-33), 2026-11-26

Real app (debug build, isolated data, models linked read-only), M4, macOS 26.5.2. Microphone = **MacBook Air Microphone**, "Others" = **MacBook Air Speakers** at 50 % speech volume, three test sentences from `say` (**Simulated speech**), Small Q8. No headphones, so the microphone heard the speakers.

| Check | Result |
|---|---|
| Unit tests `MeetingEchoTests` (echo found, misheard echo, own words kept, talking over Others kept, each word counted once) | PASS |
| First run | FAIL then fixed: **crash** (Swift exclusive-access check) when the "You" echo was transcribed before its "Others" line. Removing lines read `lines` inside `removeAll`. The echoed lines are now found first, then removed |
| After the fix: three sentences on speakers | PASS: the 3 "Others" lines are right; both "You" pieces that held the echo (14 s and 6 s) were left out; hint "…2 repeated lines were left out. Headphones give a cleaner transcript." No crash |
| Installed app and settings | installed app reopened afterwards; the only settings change was `mcpShareCalendar = false`, written by the other session's Connections test app, not this test |

Found, not fixed: with the built-in microphone in a quiet room, Whisper turned near-silence into two "You" lines of symbols (no words). The microphone also picked up people talking in the room, as it should; that screenshot was deleted, so 11.3 has no screenshot.

Not tested: a real call, a human voice talking over the speakers, Bluetooth or external speakers, a loud room. **Unit tests 163/163 pass.**

## EsyMeet 11.4: past meetings (ADR-34), 2026-11-26

Real app (debug build, isolated data and Downloads, models linked read-only), M4, macOS 26.5.2. "You" = Microsoft Teams Audio loopback, "Others" = speakers at 30 %; test speech from `say` (**Simulated speech**), Small Q8.

| Check | Result |
|---|---|
| Unit tests `MeetingStoreTests` (save, update, rename, search title/lines/any case/quotes, JSON keys don't match, kept on disk, age limit, Clear History keeps meetings, delete all, text formats) | PASS |
| Record, Stop | PASS: row saved (2 lines, 19 s), "Saved in Past meetings.", list shows it |
| Open, Rename (menu + alert) | PASS: lines shown inline; title "Budget sync" in the database and list |
| Export as Text / Markdown | PASS: both files in Downloads with header, labels and times (the test home first lacked a Downloads folder: "Couldn’t save to Downloads." shown) |
| Search | PASS: "DESIGN" finds it, "zebra" shows "No meetings match" |
| Quit and relaunch | PASS: meeting still listed |
| Delete (menu + confirm) | PASS: row gone from the database |
| Quit while recording, right after speech | PASS: the last line saved (6.5 s, 1 line), no crash report |
| "Don’t keep history" | PASS: nothing saved; page says "Not saved: …" |
| Insights tile | PASS: "2, Meetings transcribed" |
| Delete All Data | first FAIL: meetings stayed ("database is locked": History and EsyMeet cleared at once on two connections). Fixed with a 5 s busy timeout; test `twoConnectionsCanDeleteAtOnce` fails without it. After the fix: 0 meetings, 0 dictations |

Also seen: the test app's isolation didn't cover two window settings (last page and last Settings tab); they were restored by hand. A macOS prompt asking whether the test driver may control Finder appeared during the run and was left for you to answer; it covered the screenshot, which was deleted, so 11.4 has no screenshot.

Not tested: Copy and Copy for AI (they would overwrite your clipboard; their text is the same as the .txt export), real VoiceOver, a long meeting (hundreds of lines), a day limit removing an old meeting. **Unit tests 166/166 pass.**

## EsyMeet 11.5: meeting detection (ADR-35), 2026-11-26

Real app (debug build, isolated data), M4, macOS 26.5.2. A real call wasn't possible without starting the camera (FaceTime) or answering a browser's microphone prompt, so a **stand-in** was used: the test app launched with `-testCallApp co.uk.esyai.esytype`, and a second copy of it recording through `--meeting-probe` (loopback microphone; it already has microphone permission) counted as the call app.

| Check | Result |
|---|---|
| Unit tests `CallAppsTests` (Zoom, Chrome and Brave helpers, WebKit GPU = Safari, Teams 2; EsyType, Wispr Flow, Siri, partial IDs and empty don't count) | PASS |
| Process list on this Mac | Chrome and Brave show as `….helper`, Safari as `com.apple.WebKit.GPU`, FaceTime as `com.apple.avconferenced` |
| Stand-in starts using the microphone | PASS: panel shows within one 2 s check; VoiceOver sees heading "Meeting detected", the text, Not now and Start |
| Not now | PASS: panel closes, no meeting |
| Start | PASS: meeting records, panel closes |
| Stand-in stops using the microphone while the panel shows | PASS: panel closes by itself |
| Switch off | PASS: no panel. First run: the switch had no VoiceOver name, now named "Ask to transcribe when a call starts" |
| Screen capture | the panel doesn't appear in `screencapture` (hidden from screen sharing, as intended), so 11.5 has no screenshot |

Also seen: during the first run someone at the Mac clicked Start in the prompt, then Stop, Start, Stop and closed the window; those clicks weren't the test's. The test app's isolation again leaked two settings (last page, `detectMeetings`); restored by hand.

**Real browser, 2026-11-26:** a separate Chrome (throwaway profile, `--use-fake-ui-for-media-stream` so the test page needn't be allowed by hand; your own Chrome profile untouched) opened a local page that holds the microphone (`getUserMedia`, nothing recorded or sent). Core Audio showed `com.google.Chrome.helper` using input. PASS: prompt "Chrome is using the microphone. Transcribe it with EsyMeet?" after one check; closing that Chrome closed the prompt; on a second run Start began recording and closed the prompt.

**FaceTime:** this FaceTime has no Create Link, so a test needs a real call with someone; not done. FaceTime open with its camera preview doesn't use the microphone, so it correctly shows no prompt.

**Still to check (you):** a FaceTime call, Safari, Zoom if installed. **Unit tests 167/167 pass.**

## Chrome insertion fix (release QA bug 1, ADR-36), 2026-11-27

Real app `build/EsyType.app` 0.1.0 (20261127.1525), isolated data, M4, macOS 26.5.2, Chrome 158.0.8127.88 with a throwaway profile (a new Chrome each run, so its accessibility started asleep: `-25212` checked before every run). Speech: `say` through the loopback microphone (**Simulated audio**), hold-to-talk, text box focused by the page.

| Check | Result |
|---|---|
| Probe: what wakes a fresh Chrome | `AXManualAccessibility`: no (`-25205`). Reading 401 elements of the tree: no. Reading the window: no. `AXEnhancedUserInterface`: yes, after 2014–2036 ms |
| Probe: switch it back off | Chrome is asleep again at once (`-25212` for the next 60 s) |
| 4 sentences, each into a new Chrome | **PASS 4/4**: pill "Typed into Google Chrome", text in the box, clipboard restored. Before the fix: copied 3/3 |
| "Hello." with 1.6 s of recording | **PASS**: typed. Insertion came 2.9 s after the switch, so the 3 s wait wasn't needed |
| Chrome after Finder comes to the front | **PASS**: asleep again (`-25212`) |
| Log | `Focused element unavailable: AXError -25212`, `Asked the app to turn on its accessibility`, then `Dictation inserted`; no text |
| Unit tests | 167/167 pass |

**Not checked:** the 3 s wait itself (no dictation here was shorter than Chrome's wake), Electron apps, Edge/Brave/Arc, a human voice, a window manager moving Chrome while it's awake, and undo in Chrome. Your settings were backed up and are unchanged.

**More checks, 2026-11-27** (same build and setup; each in a new Chrome with accessibility asleep):

| Check | Result |
|---|---|
| Text field, contenteditable | **PASS**: typed (text field twice; the first run, right after launch, also showed a stray "No speech detected" pill from the test's first key press) |
| Password field | **PASS**: copied, not saved to History (45 entries before and after), log "Not saved to History: a password field has focus" |
| Paste Last (⌃⌘V) straight after opening Chrome: the 3 s wait | **PASS 4/5**: waited about 2 s (19 checks), then typed. 1 miss: accessibility was switched off 0.2 s into the wait, as if another app had come to the front; not reproduced in 4 more tries (the Codex app was coming to the front between test windows) |
| Brave 1.x, throwaway profile | **PASS**: typed; asleep again after leaving Brave |
| Undo (⌃⌘Z) in Chrome textarea, text field, contenteditable | **FAIL 3/3**: "Can’t undo in this app: it doesn’t let EsyType select text". Chrome accepts the selection but applies it within 20 ms; `undoLast` checks at once. Not caused by the fix (Undo code unchanged); before it, Chrome never typed, so Undo never showed |
| Moving or resizing a Chrome window by Accessibility (as window managers do) | accessibility **off**: every move and resize landed in 7–22 ms. **On**: the first landed, the second didn't land within 3 s. So the switch must stay off outside dictation, as built |

**Still not checked:** Electron apps, Edge and Arc (not installed), Align itself, a human voice.

## Undo in Chrome (ADR-36), 2026-12-01

Real app `build/EsyType.app` 0.1.0 (20261201.1819), isolated data, Chrome 158.0.8127.88 throwaway profile (new Chrome each run, accessibility asleep), **Simulated audio**. Fix: `undoLast` now gives the app up to 200 ms to apply the selection and the replacement (`settles`), because Chrome applies them a few ms later.

| Check | Result |
|---|---|
| Dictate, then ⌃⌘Z: Chrome textarea, text field, contenteditable | **PASS 3/3**: "Undo last dictation: done"; each box back to exactly its text before the dictation. Before the fix: 3/3 "doesn’t let EsyType select text" |
| Same in TextEdit (native, no wait needed) | **PASS**: typed in 0.56 s, undone exactly |
| Unit tests | 167/167 pass |

Also seen: a midnight clean-up of the scratch folder deleted the test page, so the first runs loaded Chrome's error page and copied (correct: no text box). Recreated and rerun. **Not checked:** Undo after dictating over selected text in Chrome, Electron apps.

## Word lists and learning words you fix (ADR-37), 2026-12-01

Real app `build/EsyType.app` 0.1.0 (20261201.2129), isolated data, TextEdit, loopback input, **Simulated audio** (synthetic voice). The fix was typed with real key events after selecting the word.

| Check | Result |
|---|---|
| Dictionary ▸ “Show the list” arrow, real mouse click (your data, 20261201.1958) | **PASS**: opens (ChatGPT row shown, label “Hide the list”), second click closes |
| Dictate “We met project falcon today.”, change Falcon → FALCON-9 | **PASS**: pill “Add “FALCON-9” to your dictionary?” 3.9 s later; Add → “Added to your dictionary”; entry Falcon → FALCON-9 switched on |
| Next dictation with “falcon” | **PASS**: typed “The FALCON-9 flew away today.” |
| Ordinary edit: today → tomorrow | **PASS**: no question within 10 s |
| Sarah → Zorblax, then Not now | **PASS**: pill closed; Zorblax listed under Suggestions |
| Meeting prompt: throwaway Chrome page turns on the real microphone | **PASS**: “Meeting detected” with Start and Not now after 2.5 s; Not now closed it |
| Unit tests (asides, misspellings, more names, CorrectionFinder) | 171/171 pass |
| Log | no test words in the system log; settings unchanged after the test |

**Not checked:** a human voice; Chrome or other apps for the edit watch (only TextEdit); Zoom, Teams or FaceTime for the meeting prompt; the Style switch for misspellings in the app (unit tests only).

## Dictionary hints for product names, 2026-12-02

Simulated (system voices via `say`, 9 clips, Small Q8, English pinned; the probe test was temporary and not kept).

| Prompt hint | “ChatGPT” right | “Grok” right |
|---|---|---|
| none (default) | 0/9 | 0/9 |
| “Chatgpt.” (your entry as typed) | 0/9 (“Chatgpt”) | 0/9 |
| “ChatGPT, Grok, OpenRouter.” | 8/9 | 9/9 |

Built-in names now also map “chagypity”, “chagipity”, “chat gippity”, “grock”, “groc”, “openrouter” (unit test). Unverified with a human voice.

## EsyMeet QA fixes H1, H2, M5 (ADR-38), 2026-12-02

Unit (Simulated): `MeetingEchoSoundTests`: an echo 60 ms later, 20 dB quieter, with noise, matches; talking at the same time doesn't match; the same loudness after Others has finished doesn't match; a line with no loudness scores 0. All unit tests: 174 passed.

Real device (M4, macOS 26.5.2, build 0.1.0 (20261202.1956), isolated data, Small Q8). Speech from `say` (Simulated audio).

| Check | Result |
|---|---|
| H1 repro: loopback mic "You track test. The blue project is due on Friday.", speakers 1 s later "Others track test. The orange project is due on Monday." | PASS: both lines kept, sound match 0.17, no "repeated line" notice |
| Others asks "Is the blue project due on Friday?", then You (loopback) "Yes, the blue project is due on Friday." | PASS: both kept, sound match 0.00 |
| Real echo: built-in microphone, three sentences on the speakers (volume 88 %) | PASS: 3 Others lines; both "You" pieces holding the echo left out (sound match 0.71, 0.68). Room speech in between was kept, as it should be |
| H2: CPU while recording, window on screen, nothing playing | 1.4–1.7 % (was 17–19 %) |
| H2: CPU after a sound played, then silence, window on screen | 1.9–2.2 % over 30 s (was 47–58 %) |
| H2: CPU while a sound plays on and off for 24 s (Others meter moving) | 7–11 % |
| After Stop | 0.5–0.8 % |
| M5: new text in the built app's Info.plist, Settings ▸ Permissions and onboarding | PASS (read from the built bundle). The macOS prompt itself wasn't shown again |

Not checked: a human voice, a real call, headphones, other rooms or speaker volumes for the 0.5 threshold.

## Settings to match Windows 0.7.3, 2026-12-02

- **Simulated (offscreen snapshots, light and dark, `Documentation/screenshots/settings-2026-12-02/`):** General, Meetings, History & Privacy, Permissions and About render with the new sidebar, cards and capsule buttons; folder paths are shortened to `~`; every card is full width. The thin marks at the ends of capsules in these images also appear on the older Dictionary page, so they come from the offscreen renderer.
- **Unit:** `Scripts/test.sh` 174/174.
- **Not checked in the live app:** another EsyType copy from `build/` was running, so the installed build (0.1.0 (20261202.2333)) wasn't opened. Open folder, Run setup again and the Detect meetings switch weren't pressed.
- **Release numbers (Real device, 2026-12-02):** `Scripts/install-app.sh` built and installed 0.1.1 (20261202.2346) from 0.1.0, saved 0.1.1 in `Support/Info.plist`, and the installed app is running. The version check rejects anything that isn't x.y.z and 0.1.9 becomes 0.1.10 (shell self-check).
- **Live Settings test (Real device, 2026-12-03, installed 0.1.1 (20261202.2346), driven through Accessibility, settings backed up first and restored identical):**
  - Pass: sidebar (all 10 sections incl. Meetings, version line, "On this Mac"); menu-bar menu shows "EsyType 0.1.1 (20261202.2346) · Beta".
  - General: Dark / Light / Follow Mac save and show as selected; Open at login registers EsyType as a login item and unregisters it; Hide the pill, Your name and typing speed (±5) save.
  - Recording: start/stop sounds, Volume slider, Warn when no speech (Warn after greys out when off); microphone Test ran 5 s and reported "No speech heard (-46 dBFS)" in a quiet room. Speech: Translate to English.
  - Models: Remove… asks first ("This frees 81.8 MB"); Cancel kept all 4 models.
  - Meetings: Detect meetings and Your name in meetings save.
  - History & Privacy: sizes match `du` (2.4 MB data, 1.79 GB models); both Open folder buttons open the right Finder window; Remember which app saves; Clear History… and Delete all EsyType data… ask first and Cancel keeps all 145 dictations.
  - Connections: six services listed as Planned, no buttons. Permissions: all three Allowed (Allow… not shown, so not pressed).
  - About: version, Acknowledgements expands, Run setup again opens "Welcome to EsyType" (closed again; onboarding stays complete); Close Settings closes the panel.
  - Not tested: pop-up menus (Push to talk key, Hands-free shortcut, Microphone, Warn after, Maximum length, Model, Language, Keep history): Accessibility can read them but couldn't open them here. The esyai.co.uk link wasn't opened. Confirming Remove / Clear / Delete was deliberately not done (it deletes real data).
- **Pill and prompt glass (2026-12-03, 0.1.2 (20261203.0013)):** Real device, through Accessibility: the slider starts at 0.7 ("70% · recommended"); three steps down saved 0.52 and showed Use recommended and the bright-window note; it stops at 1.0; Use recommended saved 0.7 and hid the button; settings restored to the backup. Simulated: snapshots at 70% (light, dark) and 45% (`Documentation/screenshots/settings-2026-12-02/general-glass-45-light.png`) show the preview change. Unverified: the real pill and meeting prompt on screen at other values (no Screen Recording permission for captures here).
- **0.1.3 (20261203.0022):** pill blur fades with the glass setting below 70%. Real device, owner's check 2026-12-03: the pill is visibly lighter at a low setting while holding push to talk.

## GitHub release install test (0.1.3), 2026-12-03

- **BLOCKED:** clean first-run walkthrough (no clean macOS account on this Mac). Release file checks only, Real device, on the DMG downloaded from GitHub: [GITHUB_INSTALL_TEST_2026-12-03.md](Documentation/GITHUB_INSTALL_TEST_2026-12-03.md).
- PASS: version, size, SHA-256, DMG integrity and layout, universal (x86_64 arm64), min macOS 14. Gatekeeper rejects the self-signed app, as the README's Open Anyway steps expect.
- FAIL (minor, fixed for the next release): the published `.sha256` file names `build/EsyType-0.1.3.dmg`, so `shasum -c` can't find the file. `Scripts/make-dmg.sh` now writes the bare file name.

## Production readiness audit, 2026-12-03

Full results: [ESYTYPE_PRODUCTION_READINESS_REPORT.md](Documentation/ESYTYPE_PRODUCTION_READINESS_REPORT.md). M4, 16 GB, macOS 26.5.2.
- **Unit/Simulated:** `Scripts/test.sh` 175/175 (new: `deletedTextIsNotLeftOnDisk`, which failed before the fix with the text found in `history.sqlite-wal`).
- **Real device:** all 4 models transcribe; benchmarks run one test per process (Small Q8: load 0.13 s, 11 s clip in 0.52 s, peak 444 MB; CPU-only Small RTF 1.05 at 4 threads); unload cycles flat at ~73 MB; 30 min of audio in 39.4 s, 163/163; installed app idle 21 h at 17.8 MB, no sockets; relaunch keeps settings identical; release build 0 warnings, signature valid, Gatekeeper rejects (self-signed); published DMG SHA-256 matches GitHub; pinned model URLs serve the registry's sizes and SHA-256 (HEAD only).
- **Unverified:** EsyMeet's no-model refusal in the running app; live dictation, insertion, devices, sleep/wake, offline, clean install, Intel, 8 GB, UI and VoiceOver.

## EsyMeet gibberish on noise (ADR-40), 2026-12-04

- **Simulated (synthetic noise, no microphone), M4:** before the fix, room noise that passed the old silence check came out of Small as "ʕ ʕ ʕ ʕ ʕ", "よました しょうやく" and "ʻᵕᵕᵕᵕ" (the last exactly as in the owner's meeting); Turbo with the starter prompt wrote "I'm going to go to EsyType." Mean token log-probability: speech -0.03 to -0.14, noise -0.53 to -8.1.
- **Unit/Simulated:** `Scripts/test.sh` 177/177. New: `roomNoiseIsNeverAPiece` (-49 dBFS noise passes the old check, makes no piece now), `meetingNoiseGivesNoWords` (all 4 installed models: -40 dBFS noise gives no words, jfk.wav still transcribed), meeting prompt without the starter sentence. Release build: 0 warnings.
- **Unverified:** a real meeting with the fix (needs a call and the rebuilt app); speech that is quiet or far from the mic in a real room.

## "Meeting finished?" (ADR-41), 2026-12-05

- **Unit:** `Scripts/test.sh` 179/179. New: `asksOnceWhenTheCallEnds` (no question without a call; once per call end; again for a new call), `asksAfterThreeQuietMinutesAndAgainAfterKeepRecording`.
- **Simulated (offscreen render):** the prompt (title, reason, countdown, Keep recording, End meeting) and Settings ▸ Meetings with the countdown picker at 15 seconds look right. Not rendered: the Custom field, the fill part-way through, light mode.
- **Unverified:** a real call ending in Zoom, Teams, FaceTime or a browser; muting in each app (does it let go of the microphone?); the countdown ending a meeting; pausing on hover; VoiceOver reading the prompt; the top-centre position on the notch display and on a second screen.
- **Real device, end to end (2026-12-05, installed 0.1.5 then 0.1.6, M4, Dock on the left):** a throwaway Chrome profile opening the microphone stood in for a call. "Meeting detected" appeared within 5 s; Start began recording. Closing that Chrome brought "Meeting finished?" within 5 s. **Bug found in 0.1.5:** Keep recording hid the popup but its countdown kept running and ended the meeting 1 s later; fixed in 0.1.6 (the popup's view is removed when it hides, and ending needs the popup to be showing). 0.1.6: Keep recording kept the meeting going (checked 25 s later); a second call ending asked again and, untouched, ended the meeting 15 s later and released the microphone. Popup position: 0.1.5 centred on the visible area (x 747, off centre with the Dock on the left); 0.1.6 centres on the screen (x 720 of 1440), 4 pt under the menu bar. Settings ▸ Meetings: a custom value shows Custom, the seconds field and a stepper; the stepper saves (45 → 50).
- **Still unverified:** pausing on hover, the 3-minute quiet question in a real room (unit-tested only), no question while paused, typing an out-of-range custom value, choosing from the countdown menu, VoiceOver, a real Zoom/Teams/FaceTime/Meet call and muting in it.
- **Pill look (2026-12-05), Simulated (offscreen render):** "Meeting detected · Zoom" and "Meeting finished?" pills match the Windows design. The first fill render (gradient across the whole button) lost its edge in the white middle at 45%; the fill now stretches over the filled part. Corrected fill rendered at 20/45/80%: edge visible, label readable. Settings ▸ General preview shows the new pill. Real device (0.1.7): "Meeting detected" pill with Start transcription / Not now, centred (x 720 of 1440), 46 pt tall; Not now closed it and nothing was recorded. Note: with the screen locked, offscreen renders and `recordingSoundsExistOnThisMac` stall or fail; both pass unlocked.
- **Second background and end to end (2026-12-05, 0.1.8 → 0.1.9), Real device:** the owner saw a second see-through shape around the meeting pill. Cause: the prompt window had macOS's window shadow on while the pill draws its own (the recording pill's window has it off); now off. Window capture of the pill (screen-sharing hiding briefly off, restored after) shows one clean pill; a full-screen look wasn't possible (no approval), so the owner's own look is the final check. Detection came up for a real Google Meet in Brave. Flow with the throwaway-Chrome call: Start transcription → recording; call ends → "Meeting finished?" within ~4 s with the wave fill; Not finished → still recording 25 s later; a second call ended, nothing pressed → stopped 15 s later, microphone released. The countdown's pause now reads the pointer's screen position each tick (SwiftUI onHover may not fire in a panel that never becomes key); **not tested**: the pointer was never over the pill (window captures draw a cursor at the last click point, which first looked like a hover).


## Release 0.2.0, 2026-12-10

- **When a meeting ends** settings (from Windows 0.8.0): `MeetingEndCheck` takes the quiet time; `asksAfterTheQuietTimeAndAgainAfterKeepRecording` runs at 1, 3 and 10 minutes. **Simulated** (unit).
- Settings ▸ Meetings drawn by `--render-snapshots` (throwaway HOME): the switch, "No one speaking for" (3 minutes) and the countdown in one card. **Simulated** (render). The switch turning the question off in a real meeting: **Unverified**.
- Full run: 179/179 pass; release build universal (x86_64, arm64). Installed in /Applications as 0.2.0 (20261210.1929); it launched with no errors in the log. **Real device**.
- `EsyType-0.2.0.dmg` SHA-256 `b8e3f5a7e0d327eb5c2c61c93cff7777012f03735e0779267d3eb2fe7bf684b3`, `hdiutil verify` ok.

## Release 0.3.0: update notification (ADR-42), 2026-12-10

- `UpdateCheck` unit tests: only newer versions (numbers, so 0.10.0 > 0.3.0), a development build never asks, ten bad files offer nothing (including `+1.0.0`, Arabic-Indic digits and a URL), fixed links. **Simulated** (unit). 182/182 pass.
- Dictation page banner and Settings ▸ About drawn by `--render-snapshots` with a preview version 9.9.9. **Simulated** (render).
- Installed as 0.3.0 (20261210.1935). `EsyType-0.3.0.dmg` SHA-256 `25323b89feb1302b0fb65f168c7b79d0eae23952268d3a6d4119bd815198e550`. **Real device**.

## Release 0.4.0: Help & contact (ADR-42), 2026-12-10

- `problemLogKeepsFoldersAndDevicesOut`: the home folder (any case) and a device name are replaced, new lines flattened, 50 lines kept, local date stamp. `contactMessageIsCheckedAndShapedLikeTheWebsites`: the website's fields, name split, report appended; nine bad forms refused. **Simulated** (unit). 184/184 pass.
- Send path against a local HTTP server (scratch harness, `Contact.send(_:to:)`): 200 → sent, the JSON body as above; 400 with `{"message": …}` → "Couldn’t send: Email is invalid"; nothing listening → "Couldn’t send: no connection…". **Simulated** (local server).
- **Not tested:** a real message to esyai.co.uk. Sending one would email EsyAI, so it needs the owner's go-ahead. Windows 0.10.0 recorded the website accepting its test message with the same fields.
- Settings ▸ Help & contact and the sidebar entry drawn by `--render-snapshots`. **Simulated** (render).
- `EsyType-0.4.0.dmg` SHA-256 `10dc0d92165e411ee5ecc26483ef8e202974a91732ad26080824dd12f0130739`; installed as 0.4.0 (20261210.1941). **Real device**.

## Release 0.5.0: the redesign (ADR-43), 2026-12-10

- Every page, Settings section and onboarding step drawn by `--render-snapshots` in dark and light (throwaway HOME) and looked at: Dictation, Insights, History, Dictionary, Style, Settings ▸ General. Found and fixed during the check: switch titles drawn twice beside rows that already show them; the words meter overlapping its label; field labels still in capitals. **Simulated** (render).
- Contrast of the new text colours, worked out from the tokens: wave blue text #27669A on white 6.1:1, #8FB3D1 on the dark card about 8:1; black on white and white on black for the primary button. **Simulated** (calculation). VoiceOver on the new switch (read as a switch through `accessibilityRepresentation`): **Unverified**.
- 184/184 pass. Liquid Glass itself can't be captured offscreen (ADR-11), so the glass rows are seen as their fallback in the renders.
- Installed as 0.5.0 (20261210.1957); it launched with no errors in the log and ships Instrument Serif. `EsyType-0.5.0.dmg` SHA-256 `de7fe9600ecb81769e81450c0b35e303d625cdc3666af8186ca978c816c75eb2`. **Real device**.

## Release 0.6.0: sidebar, theme picker, switches, 2026-12-10

- Main window with the sidebar shown and hidden, Settings ▸ General (light) and the welcome guide's appearance step drawn by `--render-snapshots` (throwaway HOME; `sidebarCollapsed` set only there). **Simulated** (render). The slide animation and the tooltips in the running app: **Unverified**.
- 184/184 pass.
- Installed as 0.6.0 (20261210.2002); it launched. `EsyType-0.6.0.dmg` SHA-256 `5149752bd7b5ac5fef29bbc9505b973a9e63120a18c2617c082d947d39c0fe93`. **Real device**.
- Real send to esyai.co.uk/api/contact with the app's `Contact.message`/`send` (reply address test@example.com), 2026-12-10: the website answered with an error, "Failed to send email"; the app showed it as "Couldn’t send: Failed to send email". Fields match the website's own Contact page script. **Real device**; delivery: **not working (website side, cause unknown)**.

## Windows 0.12.0–0.13.2 parity and the pill over full-screen apps, 2026-12-12

- Pill over full-screen apps: could not reproduce at status-bar level (the window server listed the pill on screen above full-screen Claude, TextEdit and a test window). Raised to screen-saver level. With 0.7.0 installed: TextEdit full screen, Right Option held by a synthetic key event while `say` spoke a sentence into the built-in mic; the pill was listed on the full-screen Space at layer 1000, and the sentence was typed into TextEdit word for word. **Real device**. The user's own full-screen app ("Plaud"): **Unverified**.
- Scratchpad (Windows 0.13.2's bug): same method with EsyType frontmost and a new note focused; "Dictation inserted", the text appeared in the note. **Real device**. The test note was deleted afterwards.
- Dictation page with program names and logos in the running app: **Real device**. Glow, History filters, Insights week list and average, Style names: `--render-snapshots` (throwaway HOME), dark and light. **Simulated** (render).
- 184/184 pass.
- Installed as 0.7.0 (20261212.0310); it launched. `EsyType-0.7.0.dmg` SHA-256 `0951b15896764cb785af98ae5eb47adb76d1745de9ba00df322b1e7cbf03c26d`. **Real device**.

## Dictation page numbers on the right at narrow widths, 2026-12-12

- `--render-snapshots` now also draws the main window at 930 and 860 pt wide (throwaway HOME): numbers on the right, banner without its wave. **Simulated** (render). Installed locally as 0.7.1 (20261212.1333); the live window (on another Space) showed the same layout. **Real device**.
- `EsyType-0.7.1.dmg` SHA-256 `3b4bf3eced632fa3ca7789864833fea3ac4d275f3ad9487c0b57b4ba2a28a80a`. **Real device**.

## Dictation banner height and wave, Email instead, 2026-12-13

- Dictation page drawn by `--render-snapshots` (throwaway HOME) at full size, 930 and 860 pt: banner and numbers card the same height at every size; wave shown at full size, hidden at 930 and 860 (banner under about 450 pt). The owner's screenshot had a banner about 575 pt wide, which now has room for the wave. **Simulated** (render). Live window: **Unverified**.
- `Contact.email` builds `mailto:info@esyai.co.uk` with subject and body, "&", "=" and "+" kept as text (unit test). That Mail opens the draft: **Unverified** (no email sent).
- Windows 0.14.0 checked line by line: kept recordings, Try again, meeting Retry and their wording not ported (ADR-44).
- 185/185 pass.
- Installed as 0.7.2 (20261213.0254); it launched. `EsyType-0.7.2.dmg` SHA-256 `5c06ec38585cfc1c451c88d0e8361e11a72c031ba76771420684e09043c620d0`. **Real device**.

## App icon from EsyType for Windows, 2026-12-13

- `Scripts/make-icon.swift` now draws Windows' `scripts/make-icons.py` variant B on Apple's 1024 grid (824 tile, 100 margin). The 256 px and 32 px frames compared by eye with Windows' shipped `128x128.png`: same bars, colours and fade. **Simulated** (render).
- Installed as 0.7.3 (20261213.0320); `NSWorkspace.icon(forFile:)` for /Applications/EsyType.app returns the new icon (macOS 26 adds its glass edge). **Real device**. Dock and Finder by eye: **Unverified**.
- `EsyType-0.7.3.dmg` SHA-256 `7319bd78a2b0f1f84ac0c48978431313e32013e28959d73c687a36fe16e74ffa`. **Real device**.

## Settings and icon as on Windows, 2026-12-13

- Icon: Windows' README logo (`src-tauri/icons/128x128.png`, nine bars) and the Mac 512 px frame compared side by side: same bars, gradient and proportions; the Mac tile sits on Apple's 824-of-1024 grid. **Simulated** (render).
- Settings ▸ Shortcuts, General, Speech, Help & contact, History & Privacy drawn by `--render-snapshots` (throwaway HOME) and compared with Windows' `docs/images/settings-0.13.2.png` and `src/settings.tsx`. **Simulated** (render). Live window: **Unverified**.
- 185/185 pass.
- Installed as 0.7.4 (20261213.0416); it launched, and macOS returns the nine-bar icon for /Applications/EsyType.app. **Real device**.
- `EsyType-0.7.4.dmg` SHA-256 `d1c58850d2258688bdcb26968fdc4b1d5f189376d13ec5be272a59b864b8f41d`. **Real device**.
