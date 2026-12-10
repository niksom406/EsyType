# EsyType: production readiness report

Date: 2026-12-03 · Source: `main` at `8b7a13d` plus this audit's fixes (uncommitted) · Installed app: 0.1.3 (20261203.0022) · Auditor: an AI agent. It has worked on this codebase before, so read this with that conflict of interest in mind.

**Test machine (the only hardware used):** MacBook Air M4, 16 GB, macOS 26.5.2, Swift 6.3.2 Command Line Tools, no Xcode.

**Evidence labels:** **Real device** = run on this Mac in this audit. **Simulated** = automated test with fixtures or a local server. **Inspected** = code read, not run. **Prior report** = a dated earlier QA report, not re-run here. Only Real device and Simulated rows count as PASS or FAIL in §3.

---

## 1. Executive summary

- **Overall health: good for a beta.** The core works on the M4: the build is clean, all automated tests pass, all 4 models transcribe correctly, 30 minutes of audio is handled in one call, memory doesn't grow across load/unload cycles, and the running app opens no network sockets.
- **Production readiness: NOT READY FOR PRODUCTION.** The blockers are about distribution and unverified ground, not broken core code:
  1. **No Developer ID signature or notarisation.** Gatekeeper rejects the app. The shipped build also turns off library validation. This needs a paid Apple Developer account (blocked).
  2. **The bundled whisper.cpp (b5454, May 2025) predates several published CVE fixes.** Model files are hash-pinned, which blocks the model-loader ones, but the dependency should be upgraded and re-benchmarked.
  3. **Not re-verified in this audit:** dictation with a human voice and the real microphone, insertion into apps, a clean-Mac install, Intel Macs, 8 GB Macs, Bluetooth microphones, sleep/wake, VoiceOver. No human was available, and this session has no screen capture. The last dated end-to-end evidence is from 2026-11-26.
- **Found and fixed in this audit (5):**
  - **P1 privacy:** deleted History and meeting text stayed readable in `history.sqlite-wal`. It also went into Time Machine backups.
  - **P2:** EsyMeet started recording without a speech model, then lost the audio.
  - **P3:** the microphone name was written to the system log unredacted.
  - **P3:** dead code kept every transcript in memory, including password-field dictations.
  - **P3:** 2 Swift 6 concurrency warnings.
- **Next steps:**
  1. Run the manual checks in §4.3 on this build.
  2. Get a Developer ID and notarise.
  3. Upgrade whisper.cpp in its own ADR, then re-run `Scripts/test.sh` and the benchmarks.
  4. Test on an Intel Mac and an 8 GB Mac.

## 2. Architecture assessment

**Stack:** Swift 6 SwiftPM package. Three targets:
- `EsyTypeCore`: logic, unit-tested.
- `WhisperEngine`: the only whisper.cpp caller.
- `EsyType`: AppKit lifecycle with SwiftUI views, a menu-bar app.

whisper.cpp comes as a prebuilt universal xcframework, pinned by URL and SHA-256. There are no other third-party dependencies. Storage:
- SQLite (`history.sqlite`, WAL) for History and meetings.
- JSON files for the dictionary, snippets, notes and insights.
- `UserDefaults` for settings.

Logging uses OSLog.

**Audio path (inspected and unit-tested):**

```
Microphone (AVAudioEngine input, chosen device or system default)
 → tap, 2048-frame buffers, device's own rate and channels           AudioRecorder.tapAndStart
 → AVAudioConverter → 16 kHz mono Float32, sliced ≤4096 frames        AudioRecorder.convert
 → in-memory array under an unfair lock, capped at maxSeconds/30 min  (never written to disk)
 → silence gate (−50 dBFS meter floor, ≥0.3 s)                        AudioRecorder.isSilent / RecordingMonitor
 → whisper_full (Metal on Apple Silicon, CPU on Intel), dictionary prompt   WhisperCppEngine.transcribe
 → TextCleanup → Style (per app) → Dictionary → Snippets              DictationController.transcribe
 → History (SQLite, skipped for password fields) + Insights (counts only)
 → TextInserter: Accessibility focus check → clipboard snapshot → ⌘V to target pid → restore clipboard after 500 ms,
   or leave the text on the clipboard when pasting isn't safe
```

**Strengths:**
- Small files and one-way dependencies.
- A pure, tested shortcut state machine (`DictationMachine`).
- The engine sits behind one actor.
- Model installs are atomic and checked by size and SHA-256.
- The clipboard is restored only if the user hasn't copied something since.
- Logs carry stages and counts, not text.

**Weaknesses and technical debt:**
- `whisper_full` can't be interrupted. Esc during transcription drops the result but the decode runs to the end (no `abort_callback`). It also blocks a cooperative-pool thread while it runs.
- One fixed 500 ms clipboard-restore delay for every app (`TextInserter.restoreDelay`, marked as a `shortcut:`).
- At launch, `ModelStore.installed()` checks size only. A same-size corrupted file passes until whisper fails to load it, and the error then says to remove and re-download it.
- No app-level UI tests. Those need Xcode (XCUITest), which this Mac doesn't have.
- The release binary isn't stripped and no dSYM is archived, so crash reports from users can't be symbolicated reliably.
- **Race conditions:**
  - Inspected: recorder state is behind an unfair lock; the engine is stopped before its tap is removed (fixes a crash from 2026-11-22); hotkey callbacks run on the main actor; quitting waits for a running transcription.
  - No new race found. Concurrency under real use wasn't stress-tested in the live app in this audit.

## 3. Test execution summary

Counts are this audit's test IDs (§4). The 175 automated tests count as one row each per category where they apply (F2, M8). Their own counts are in §4.

| Test category | Total | Passed | Failed | Not tested |
|---|---:|---:|---:|---:|
| Functional | 18 | 6 | 0 | 12 |
| Audio | 8 | 2 | 0 | 6 |
| AI models | 11 | 9 | 0 | 2 |
| Performance | 7 | 5 | 0 | 2 |
| Security | 7 | 5 | 2 | 0 |
| Privacy | 8 | 6 | 2 (both fixed) | 0 |
| UI/UX | 6 | 0 | 0 | 6 |
| Compatibility | 6 | 3 | 0 | 3 |
| Release | 10 | 5 | 3 | 2 |

## 4. Detailed test results

### 4.1 Functional

| ID | Test | Expected | Actual | Result | Sev | Evidence |
|---|---|---|---|---|---|---|
| F1 | Debug build | Builds, 0 warnings | Built. 2 warnings at first, 0 after fix B5 | PASS | P3 (fixed) | `swift build` |
| F2 | Automated suite | All pass | 175 passed, 5 opt-in skipped, 0 failed (174 before B1's new test) | PASS | – | `Scripts/test.sh` |
| F3 | Graceful quit and relaunch of installed app | Quits via AppleScript, reopens | Quit in <10 s; new pid running; no error or fault in its log | PASS | – | Real device |
| F4 | Settings survive restart | Identical | `defaults export` before and after: identical | PASS | – | Real device |
| F5 | Long-running idle stability | No growth or crash | Ran 21 h 9 min before F3: RSS 17.8 MB, 0.3 % CPU | PASS | – | Real device, `ps` |
| F6 | Launch to usable | A few seconds | Stores loaded within 1.56 s of `open`. That's an upper bound, measured by polling the log | PASS | – | Real device |
| F7 | Launch from Finder, Dock, login item | – | – | NOT TESTED | – | Needs desktop control. Login item: Prior report 2026-12-03 PASS |
| F8 | Sleep/wake (idle and while recording) | – | – | NOT TESTED | – | Would sleep the owner's Mac |
| F9 | Force-quit recovery | – | – | NOT TESTED | – | Prior report: EsyMeet M3 is open (an interrupted meeting isn't marked) |
| F10 | Push-to-talk and hands-free dictation, real mic | – | – | NOT TESTED | – | No human voice. Prior report 2026-11-26: 8 recordings typed |
| F11 | Shortcut rules (taps, double-tap, modifiers, Esc, busy) | – | – | Simulated PASS inside F2 | – | `DictationMachineTests`. Real keys not tested |
| F12 | Custom shortcut conflict | – | – | NOT TESTED | – | Conflict message inspected only |
| F13 | Insertion matrix (TextEdit, Notes, Safari, Chrome, Terminal, password field) | – | – | NOT TESTED | – | Prior report 2026-11-26/27: all typed or copied as designed |
| F14 | Clipboard preserved after a paste | – | – | Simulated PASS inside F2 | – | `PasteboardTests` |
| F15 | Paste Last, Undo Last | – | – | NOT TESTED | – | – |
| F16 | Microphone denied or revoked | – | – | NOT TESTED | – | Would change the owner's permissions. Code path inspected |
| F17 | Accessibility not allowed → copies instead | – | – | NOT TESTED | – | Inspected |
| F18 | Model switching while recording or transcribing | Uses the model captured at start | – | NOT TESTED | – | Inspected: `self.model` is captured at start, so a switch applies to the next dictation |

### 4.2 Audio

| ID | Test | Expected | Actual | Result | Sev | Evidence |
|---|---|---|---|---|---|---|
| A1 | Conversion, chunking, level meter, silence gate, input list | Correct | Pass | PASS | – | Simulated: `AudioRecorderTests`, `LevelMeterTests`, `AudioInputsTests`, `RecordingMonitorTests` |
| A2 | 30-minute recording in one call | ≥90 % of repeats, no early stop | 1793 s → 163/163 repeats, 39.4 s, peak 719 MB | PASS | – | Real device, Small Q8, `longAudio` |
| A3 | Built-in mic, quiet and noisy rooms | – | – | NOT TESTED | – | No human voice |
| A4 | USB or Bluetooth mic, device switch mid-recording | – | – | NOT TESTED | – | Hardware. Code keeps the audio and restarts on the new input (inspected) |
| A5 | Mic unplugged mid-recording | – | – | NOT TESTED | – | – |
| A6 | Low or high input volume, clipping | – | – | NOT TESTED | – | – |
| A7 | Screen locked while recording | – | – | NOT TESTED | – | – |
| A8 | Accents (Indian, British, American English), Hindi, Marathi | – | – | NOT TESTED | – | Needs recorded clips. Only `jfk.wav` and a `say` clip exist |

### 4.3 AI models

| ID | Test | Expected | Actual | Result | Sev | Evidence |
|---|---|---|---|---|---|---|
| M1 | Each installed model transcribes `jfk.wav` | Phrase found, language "en" | 4/4 | PASS | – | Real device (F2) |
| M2 | Dictionary prompt spells "EsyType" and keeps the full stop | 2 hits, ends "." | 4/4 | PASS | – | Real device (F2) |
| M3 | A non-model file is refused | `cannotLoadModel` | Thrown | PASS | – | F2 |
| M4 | Load → transcribe → unload ×4, per model | No growth | Base 73,73,73,73 MB; Small 74 ×4; Turbo Q5 72–73; Turbo Q8 71–72 | PASS | – | Real device, `unloadCycles` |
| M5 | Benchmark every model (§6) | Measured | Done | PASS | – | Real device |
| M6 | The pinned Hugging Face URLs still serve the registry's files | Exact size and SHA-256 | HEAD only, nothing downloaded: all 4 `x-linked-size` = registry bytes and `x-linked-etag` = registry SHA-256 | PASS | – | Real device, `curl -I` |
| M7 | Installed files match the registry | Same SHA | `registry.json` hashes = `MODEL_REGISTRY` / `ModelCatalog` | PASS | – | Inspected file |
| M8 | Download, resume, ignored Range, corrupt, oversize, retry, give up, duplicate, cancel, remove | As designed | All pass | PASS | – | Simulated, local HTTP server (`HTTPDownloads`, `ModelStoreTests`) |
| M9 | Insufficient disk | Refuses with shortfall | Pass | PASS | – | Simulated (`DiskSpace` tests) |
| M10 | Real Hugging Face download and resume | – | – | NOT TESTED | – | `realDownloads` re-downloads into the real models folder (CLAUDE.md: don't download just to test). M6 covers the URLs |
| M11 | Remove or re-install a model in the app | – | – | NOT TESTED | – | Would delete the owner's model. Prior report: Remove… asks first |

### 4.4 Performance

| ID | Test | Result | Evidence |
|---|---|---|---|
| P1 | Model load and latency, all 4 models, Metal | PASS (measured, §6) | Real device |
| P2 | CPU-only (Intel path) Small | PASS (measured: RTF 1.05 at 4 threads) | Real device, `ESYTYPE_CPU=1` |
| P3 | Memory returns after unload | PASS (~73 MB) | M4 |
| P4 | 30 min audio | PASS (A2) | Real device |
| P5 | Idle footprint | PASS (17.8 MB RSS, 0.3 % CPU, model unloaded) | F5 |
| P6 | 50–100 consecutive live dictations | NOT TESTED | Needs a voice or loopback rig plus desktop control |
| P7 | Battery and GPU utilisation | NOT TESTED | No `powermetrics` without sudo |

### 4.5 Security

| ID | Test | Expected | Actual | Result | Sev |
|---|---|---|---|---|---|
| S1 | Hard-coded keys, tokens, passwords | None | None (grep) | PASS | – |
| S2 | Shell or command execution, AppleScript, `system`/`popen` | None | None in `Sources` | PASS | – |
| S3 | SQL injection | Parameterised | All statements use bound `?`. Search with `%` and `'` is tested | PASS | – |
| S4 | File deletion stays in Application Support | Yes | Deletions only in `ModelStore` (its folder), `GoogleCalendar` (its file) and debug-only `Snapshots` | PASS (inspected) | – |
| S5 | Debug-only command-line hooks absent from release | Absent | `--render-snapshots` and `--meeting-probe` strings: 0 in the release binary | PASS | – |
| S6 | Dependency vulnerabilities | None known | whisper.cpp b5454 (May 2025) is older than published fixes: CVE-2026-110810 (`whisper_model_load` out-of-bounds read, fixed 1.9.5), CVE-2026-10298 (model-load null dereference, ≤1.8.2), CVE-2026-17512 (`log_mel_spectrogram` out-of-bounds read, low, fix pending upstream). The model-load ones need a crafted model file: EsyType downloads only SHA-pinned files, but loads whatever sits in its own folder at the registry's size. No SwiftPM vulnerability scanner is available | FAIL | P2 |
| S7 | Hardened runtime and entitlements | Minimal | Runtime on; mic entitlement only; **`disable-library-validation` in every non-Developer-ID build, including the published DMG** | FAIL | P2 (part of B7) |

### 4.6 Privacy

| ID | Test | Expected | Actual | Result | Sev |
|---|---|---|---|---|---|
| V1 | Network sockets while idle (21 h) and right after relaunch | None | `lsof -i`: none, both times. Relaunch log shows CFNetwork settings read, no connection | PASS | – |
| V2 | Network code limited to models and the opt-in calendar | Yes | `ModelStore`, `GoogleCalendar`, `CalendarConnection` only. Calendar shows as "Planned" with no Connect button | PASS | – |
| V3 | `Scripts/privacy-check.sh` | All pass | 8/8 | PASS | – |
| V4 | No audio files on disk | None | None | PASS | – |
| V5 | Data files owner-only | 0600 | All `history.sqlite*` and JSON stores 0600 | PASS | – |
| V6 | Values logged as public | Not user-derived | Microphone name (often "Name's AirPods") was public | FAIL → fixed (B3) | P3 |
| V7 | Deleted text removed from disk | Not recoverable | Found in `history.sqlite-wal` after Delete All | FAIL → fixed (B1) | P1 |
| V8 | Transcripts in memory only as long as needed | – | Unused `InsightsModel.last` kept every transcript | PASS after fix (B4) | P3 |

### 4.7 UI/UX and accessibility: NOT TESTED in this audit

Not tested: onboarding, every page, the pill states, model download progress, light and dark, keyboard navigation and VoiceOver. This session has no Screen Recording permission and no human present.

The last UI evidence is dated:
- 2026-12-03 live Settings test (`TESTING.md`).
- 2026-11-26 release E2E.
- 2026-12-02 EsyMeet QA.

Open UI items from those reports are listed in §5.2.

### 4.8 Compatibility

| ID | Test | Result | Evidence |
|---|---|---|---|
| C1 | Universal binary (arm64 + x86_64) | PASS | `lipo` on the release build and on the DMG's app |
| C2 | Minimum macOS consistent | PASS: app `LSMinimumSystemVersion` 14.0 = binary `minos` 14.0; whisper.framework `minos` 13.3 | `otool -l` |
| C3 | Apple M4, 16 GB, macOS 26.5.2 | PASS (everything above) | Real device |
| C4 | Intel Mac | NOT TESTED | No hardware. P2 shows CPU Small runs at about real time on the M4, so Small may be slower than real time on older Intel CPUs |
| C5 | M1/M2/M3, 8 GB, 32 GB | NOT TESTED | No hardware |
| C6 | macOS 14.x and 15.x | NOT TESTED | No other OS. EsyMeet "Others" needs 14.2+ (by design) |

### 4.9 Release

| ID | Test | Result | Evidence |
|---|---|---|---|
| R1 | Release build, universal, 0 warnings | PASS | `Scripts/build-app.sh release` → 0.1.3 (20261203.2140), 48 s |
| R2 | `codesign --verify --deep --strict` | PASS | Release build, installed app, DMG app |
| R3 | Gatekeeper (`spctl --assess`) | FAIL: "rejected", self-signed "EsyType Dev", no Team ID | Installed app and DMG app |
| R4 | Notarisation | NOT TESTED (blocked): needs a Developer ID | – |
| R5 | Published DMG = local DMG | PASS: SHA-256 `fd7b8db9…4eb5` matches GitHub's asset digest; `hdiutil verify` VALID | `gh release view` |
| R6 | DMG layout and contents | PASS: EsyType.app plus an Applications link; version 0.1.3; 32 MB app | Mounted read-only |
| R7 | Info.plist: bundle ID `co.uk.esyai.esytype`, name, icon, version, usage strings | PASS | Inspected |
| R8 | Clean-Mac install, first-run onboarding, uninstall, reinstall | NOT TESTED (blocked): no clean macOS account | Prior report 2026-12-03 |
| R9 | Update mechanism | FAIL (missing): no updater; users reinstall from GitHub | Inspected |
| R10 | Debug symbols archived | FAIL (P3): no dSYM kept | Inspected |

### 4.10 How to verify what wasn't tested (manual protocol)

Run these on the installed build after this change is installed with `Scripts/install-app.sh`:

1. **Dictation (F10, A3):**
   - Hold Right ⌥, say "Testing EsyType one two three." in TextEdit, Notes, Safari, Chrome and Mail.
   - Expect the text typed and the clipboard unchanged.
   - Repeat 50 times. Watch `Activity Monitor ▸ EsyType ▸ Memory` before and after: expect no steady climb.
2. **Hands-free and Esc (F11):** press the hands-free shortcut, speak, then press it again. Repeat, but press Esc while it transcribes: expect nothing typed.
3. **Devices (A4, A5):** start dictating on the built-in mic, connect AirPods mid-sentence: expect one transcript. Unplug a USB mic mid-recording: expect the audio up to that point to be transcribed.
4. **Sleep/wake (F8):** close the lid for 1 minute, open it, dictate. Repeat with the lid closed while recording.
5. **Offline:** turn Wi-Fi off, quit and reopen EsyType, dictate: expect it to work. Then press Download on any model: expect a clear network error.
6. **Delete check (B1):**
   - Dictate a unique word, then delete it in History.
   - Run `grep -c <word> ~/Library/Application\ Support/EsyType/history.sqlite*`: expect 0 for every file.
7. **EsyMeet without a model (B2):**
   - Run in a test account with no models.
   - EsyMeet ▸ Start: expect "Download a speech model in Settings ▸ Models." and no recording.
8. **Clean Mac (R8):** in a new macOS user account, install from the GitHub DMG and follow onboarding through the first dictation. Then uninstall with the README steps.
9. **Intel / 8 GB (C4, C5):** on each machine, run `ESYTYPE_BENCH_MODEL=<id> Scripts/test.sh --filter WhisperEngineTests.benchmark` for each installed model, and record the results in `TESTING.md`.

## 5. Bugs

### 5.1 Found in this audit

| # | Sev | Bug | Root cause | Impact | Fix | Regression test | Remaining concern |
|---|---|---|---|---|---|---|---|
| B1 | **P1** | Deleted History and meeting text stays readable on disk | SQLite WAL mode keeps old page images in `history.sqlite-wal` until a checkpoint resets it. Apple's SQLite defaults to `secure_delete = FAST`, which doesn't promise to zero freed space | "Delete", "Clear History", "Delete All Data" and retention trimming left the text recoverable by anyone with file access, and in Time Machine backups | `HistoryStore`: `PRAGMA secure_delete = ON` per connection; `PRAGMA wal_checkpoint(TRUNCATE)` after every `DELETE` or `UPDATE` (best effort; ignored if busy) | `deletedTextIsNotLeftOnDisk` (failed before the fix, found in `-wal`; passes after) | Pages freed **before** this fix keep old text until SQLite reuses them. A one-off `VACUUM` would scrub them. Not added |
| B2 | P2 | EsyMeet records with no speech model and loses the audio (EsyMeet QA M1, 2026-12-02, still open) | `MeetingModel.start()` didn't check for a model; the first piece failed 5+ s later | A meeting's audio lost silently at first | `start()` refuses with "Download a speech model in Settings ▸ Models."; the app supplies `hasModel` | None: the app target has no unit tests (no Xcode). Compiles; manual step 7 | Unverified in the running app |
| B3 | P3 | Microphone name logged as public | `privacy: .public` on `inputDescription` | Bluetooth names often carry the owner's name; stays on the Mac | Now `.private` | Trivial; none | Diagnostics now show `<private>` unless private data logging is enabled |
| B4 | P3 | `InsightsModel.last` kept every transcript, including password-field dictations, in memory | Left over from an earlier screen; nothing reads it | Memory only | Deleted | Trivial; none | – |
| B5 | P3 | 2 Swift 6 warnings: non-Sendable function in `Binding(set:)` | Passing a stored closure directly | Possible data-race diagnostics; noise | `set: { toggle($0) }` in Dictionary and Snippets rows (annotating the type crashed the compiler) | Build: 0 warnings | – |
| B6 | P2 | whisper.cpp b5454 older than CVE fixes (S6) | Pinned May 2025 build | Local, needs a crafted model or audio | **Open:** upgrade in an ADR, re-run all engine tests and benchmarks | – | Newer builds may change speed and accuracy |
| B7 | P1 (release) | Not Developer-ID-signed or notarised; library validation off in the shipped build | Owner's beta decision; no paid account | Gatekeeper blocks first launch; another dylib could be loaded into a process that holds mic and Accessibility permission | **Open (blocked)** | – | – |
| B8 | P3 | Delete All Data doesn't clear Paste Last's in-memory transcript | `DictationController.lastTranscript` isn't reset | ⌃⌘V still pastes the last dictation until quit | **Open** | – | – |
| B9 | P3 | At launch, installed models are checked by size only | `ModelStore.installed()` | A same-size damaged file shows as installed; load fails with a clear message | **Open** (hashing 0.9 GB at every launch costs time) | – | – |

### 5.2 Still open from earlier reports (not re-tested here)

- **Release E2E 2026-11-26:**
  - 2: no EsyMeet indicator in full-screen apps (P2).
  - 3, and EsyMeet L6: System Audio Recording isn't listed in Permissions (P3).
  - 4: MCP message points to a missing button (P3).
  - 5: pill glass look (P3).
  - 6: a password field is logged as "no editable text focus" (P3).
  - 7: tests leave temp folders behind (P3).
- **Cleanup 2026-11-25:** bug 11: unclear audio can take up to 12 s to transcribe; Esc doesn't stop the decode (P2).
- **EsyMeet 2026-12-02:**
  - M2: dictation is captured into the meeting (P2).
  - M3: an interrupted meeting isn't marked (P2).
  - M4: EsyMeet controls can't be reached by keyboard (P2, accessibility).
  - L1–L5, L7, L8 (P3).
- **Connections 2026-11-26:** M1 and L1–L6. The feature is hidden as "Planned".

## 6. Performance benchmark

Real device: M4, 16 GB, macOS 26.5.2, Metal, debug test build. Input: `jfk.wav` (11 s, 16 kHz mono). Each model ran in its own process, one test at a time.

| Model | File | Load | First transcription | Warm 11 s | RTF | Warm 3 s clip | Peak memory | After unload |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Base Q8 | 82 MB | 0.12 s | 0.20 s | 0.17 s | 0.015 | 0.13 s | 206 MB | 73 MB |
| Small Q8 | 264 MB | 0.13 s | 0.52 s | 0.52 s | 0.048 | 0.53 s | 444 MB | 75 MB |
| Turbo Q5 | 574 MB | 0.56 s | 2.56 s | 2.70 s | 0.245 | 2.58 s | 725 MB | 74 MB |
| Turbo Q8 | 874 MB | 0.88 s | 2.24 s | 2.77 s | 0.252 | 2.67 s | 1026 MB | 74 MB |
| Small Q8, **CPU only**, 4 threads (Intel path) | 264 MB | 0.44 s | 11.72 s | 11.57 s | 1.05 | 11.61 s | 487 MB | – |

- **Load times are warm-cache.** The model files were already in the file cache, so a cold first load after a reboot takes longer.
- **Short clips cost as much as 11 s ones.** whisper pads every clip to 30 s, so a 3 s dictation costs as much as an 11 s one.
- **The app uses more threads on Intel.** It runs Intel Macs on all physical cores, not the 4 threads measured here.
- **Long audio:** Small Q8, 1793 s in 39.4 s (RTF 0.022), peak 719 MB.
- **App process:**
  - Idle with the model unloaded: 17.8 MB RSS, 0.3 % CPU.
  - Right after a relaunch with the window open: 122 MB RSS.
  - Startup ≤ 1.6 s.
- **Disk:** app 32 MB (whisper.framework 15 MB); DMG 10.9 MB; models as listed above.
- **Not measured:** battery, GPU utilisation, live end-to-end latency. The last live figures (Prior report 2026-11-26) were 0.84–3.16 s from release to text for 3.7–88 s recordings.

## 7. Security and privacy findings

- **Network:**
  - Verified traffic: none while idle (21 h) or after a relaunch.
  - In code, the only network users are model downloads (Hugging Face, pinned revision `5359861…`, ephemeral session, HTTPS) and the Google Calendar connection, which is opt-in and hidden as "Planned".
  - Neither the dictation path nor EsyMeet's has network code.
  - No telemetry, analytics or update checks.
  - **Unverified here:** traffic during a live dictation and during a model download. The 2026-11-26 report saw no sockets during dictation.
- **Storage:**
  - Everything lives in `~/Library/Application Support/EsyType`. History and meetings are in SQLite, mode 0600; the JSON stores are 0600.
  - Models are 0644: public files.
  - No audio on disk. Recordings stay in memory, capped at 30 minutes.
  - After B1, deletes are scrubbed from the WAL and from database pages.
- **Logs:**
  - Stages, timings, counts and fixed messages only.
  - whisper.cpp logging is silenced and its print flags are off.
  - After B3, no user-derived value is public.
- **Permissions:**
  - Microphone: dictation and meetings.
  - Accessibility: insertion.
  - Input Monitoring: the hold key, through a listen-only tap that reads key codes only.
  - System Audio Recording: EsyMeet's Others track.
  - The only entitlement is `device.audio-input`.
- **Clipboard:**
  - The text goes on the clipboard marked Transient/Concealed, so clipboard managers skip it.
  - The user's clipboard is put back unless they copied something since.
- **Password fields:** text is copied rather than typed, and isn't saved to History.
- **Weaknesses:** B6 (dependency CVEs), B7 (signing and library validation). Anyone with the user's file access can replace a model file of the same size (B9). That needs user-level access, which already exposes History.

## 8. Release checklist

| Criterion | Status |
|---|---|
| Application launches reliably | PASS on M4 (F3–F6); clean Mac NOT TESTED |
| Microphone permissions work correctly | NOT TESTED in this audit |
| Recording is stable | PARTIAL: 30-min engine path PASS; live mic NOT TESTED |
| Transcription works correctly | PASS for English on 4 models (M1, M2); other languages and accents NOT TESTED |
| Text insertion works correctly | NOT TESTED in this audit (Prior report PASS) |
| Global keyboard shortcuts work | Simulated PASS (state machine); real keys NOT TESTED |
| Model downloads are reliable | Simulated PASS (M8, M9); live URLs PASS (M6); real download NOT TESTED |
| Model switching works | NOT TESTED |
| Offline functionality is verified | NOT TESTED (no sockets observed; Wi-Fi not turned off) |
| No known critical privacy issue remains | PASS after B1 fix (residual: pre-fix freed pages) |
| No known critical security issue remains | FAIL: B7 (unsigned or self-signed, library validation off); B6 open |
| No known critical crash remains | PASS: none known (no new crash reports examined beyond logs) |
| Performance acceptable on supported hardware | PASS on M4; Intel and 8 GB NOT TESTED |
| Memory usage is stable | PASS (M4, A2, F5) |
| Installation works on a clean Mac | NOT TESTED (blocked) |
| Code signing is verified | PARTIAL: signature valid; not Developer ID |
| Notarisation is verified | NOT TESTED (blocked) |
| Regression tests pass | PASS (175/175) |
| Release build is verified | PASS (R1, R2) |

## 9. Final recommendation

**NOT READY FOR PRODUCTION.**

The local-first core is sound and was measured working on an M4. The privacy leak found in this audit is fixed and has a test. The build is still a good public **beta** for Apple Silicon users who accept the Open Anyway step.

It isn't a production release yet, for these reasons:
1. It isn't Developer-ID-signed or notarised, and library validation is off (blocked: paid Apple account).
2. Its whisper.cpp is behind published CVE fixes.
3. The live paths weren't re-verified on this build: dictation with a real voice, insertion, devices, sleep/wake, offline, clean install.
4. Intel and 8 GB Macs have never been tested on real hardware.
5. Open P2 items: EsyMeet M2, M3, M4 and E2E bug 2; slow transcription of unclear audio, which can't be cancelled.
