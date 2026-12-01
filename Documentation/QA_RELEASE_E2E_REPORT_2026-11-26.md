# EsyType release QA: end-to-end test of the current working tree, 2026-11-26

**Recommendation: ready for a small private beta of dictation in native apps and Safari, and of EsyMeet as Beta. Not ready for a wider beta** until bug 1 (Chrome copies instead of typing) is fixed or clearly explained in the app.

**Direct answer: why did it say "Copied — press ⌘V"?** In an ordinary Chrome text box it is an **existing compatibility limitation, not a permissions issue and not a regression from the latest build**. Chrome keeps its accessibility support asleep until an assistive app wakes it. EsyType asks Chrome which element has focus, gets no answer (`AXError -25212`), and safely copies instead of pasting (3/3). The same Chrome text box typed 3/3 once its accessibility was awake. The commit `7c17579` asks in the same way and also copies when there is no answer, so the recent role check did not cause it (code comparison; the older build was not run). Every other copy seen in this run was an expected safe copy: password field, no text field focused, app switched mid-recording.

**Independence:** the tester (Claude) also wrote much of this app, so this is not a truly independent review. **No product code, tests, existing documentation, settings or user data were changed.** All audio was synthetic speech (`say`): **Simulated audio** unless stated. Nothing here proves quality with a human voice.

Labels: **PASS / FAIL / BLOCKED / NOT TESTED**. PASS = observed in this run.

## 1. Environment and tested app

| Item | Value |
|---|---|
| Mac | MacBook Air M4 (Mac16,13), 16 GB, macOS 26.5.2 (25F84) |
| Source | Uncommitted working tree (85 changed or new files) on `7c17579` |
| Tested app | `/Users/nikitasomani/projects/EsyType/build/EsyType.app`, **0.1.0 (20261126.2220)**, universal (x86_64, arm64), binary SHA-256 `065c0fe060e572ea…`. The menu bar shows the same version |
| Previously installed | `/Applications/EsyType.app` 0.1.0 (20261126.2154), not replaced |
| Signing | "EsyType Dev" self-signed, hardened runtime, `codesign --verify --strict` valid, `spctl` rejected (not notarised) |
| Permissions (Settings ▸ Permissions) | Microphone, Accessibility, Input Monitoring: Allowed. System Audio Recording: worked (the "Others" track recorded) |
| Models | Base Q8, Small Q8, Turbo Q5, Turbo Q8 installed. Active: Small Q8 (default) |
| Disk | 1.9–2.1 GB free throughout |
| Isolation | The tests ran the new build with a separate home folder (`CFFIXED_USER_HOME`) and the real models linked read-only. macOS shares the *settings* anyway: two window settings (last page, last Settings tab) changed during the run and were put back by hand |
| Audio | "You" / dictation: the Microsoft Teams Audio loopback device as the microphone (Simulated audio). "Others": the MacBook speakers at 30 % speech volume |

## 2. Build and unit tests

| Step | Result |
|---|---|
| `Scripts/test.sh` | **PASS**, 167/167, exit 0, 12.4 s |
| `Scripts/build-app.sh` | **PASS**, exit 0, "Built build/EsyType.app, version 0.1.0 (20261126.2220)" |
| Built app = tested app | **PASS**, version in the menu bar and `Info.plist`; meeting detection strings present |

## 3. Feature matrix

| Area | Result | Notes |
|---|---|---|
| Launch, quit, relaunch (×9) | PASS | No crash reports during the run; microphone released when idle |
| Menu bar menu | PASS (items present) | Version, model, Start/Stop, Paste Last, Undo, Preview, Open, Settings, Welcome Guide, Quit. Paste Last, Undo and Welcome Guide not run |
| Pages: Dictation, EsyMeet, Insights, History, Dictionary, Snippets, Style, Scratchpad | PASS (open and render) | Contents not exercised beyond EsyMeet and Dictation |
| Settings tabs: General, Shortcuts, Recording, Speech, Models, History & Privacy, Connections, Permissions, About | PASS (open) | Models shows all 4 installed with Remove…; nothing removed or downloaded |
| Light theme | PASS | Dictation page screenshot. Dark seen on EsyMeet earlier today. System theme NOT TESTED |
| Onboarding | NOT TESTED | Not reset (needs approval) |
| Keyboard navigation, real VoiceOver | NOT TESTED | Accessibility labels read through the accessibility tree only |
| Hold to talk, hands-free, double-tap | PASS | All typed into TextEdit |
| Stop from shortcut, from pill | PASS | |
| Esc cancel, pill cancel | PASS | Nothing typed |
| One-word recording | PASS | "Yes." |
| Silence | PASS | "No speech detected", nothing typed |
| Relaunch then dictate | PASS | With Base, Turbo Q8 and Small |
| Recording limit | PASS | Limit set to 15 s for one launch: "1 min left", "Stopping in 10 s"… stopped at 15.0 s, all of it transcribed and typed |
| Insertion matrix | see §5 | |
| Pill over full-screen apps | PASS | §6 |
| Pill clicks pass through | PASS | A click in the pill's transparent margin reached Safari |
| Pill hidden from screen sharing (default) | PASS | On screen 89/89 samples, absent from the screenshot |
| Pill glass quality | FAIL (cosmetic) | Bug 5 |
| Text Cleanup: fillers, repeated words, email, version, "very very" kept | PASS | Real dictation |
| Cleanup switches all off | PASS | "Um" and "the the" kept as spoken |
| Each cleanup switch on its own, protected URLs/paths/decimals, Hindi/Marathi | NOT TESTED in the app | Unit tests pass |
| Dictionary, snippets, placeholders, Style modes, per-app rule, Use Original | NOT TESTED in the app | Unit tests pass |
| EsyMeet | PASS with one gap | §7 |
| Meeting detection (browser) | PASS | Chrome page using the microphone → prompt; Start; closes with the call (earlier today) |
| Connections without credentials | PASS | Google Calendar, Outlook, Gmail, Slack, Notion, Fireflies all "Planned — not connected", no Connect button |
| MCP off by default; fails closed | PASS | `mcpShareCalendar` = 0; `EsyType --mcp`: calendar tools return "isn't sharing", `history` → "Unknown tool", `../history.sqlite` refused, `resources/list` → "Method not found" |
| MCP setup instructions | BLOCKED | The MCP section is hidden until Google Calendar is configured |
| Google sign-in, refresh, Disconnect, real MCP client | BLOCKED | No approved test credentials |
| Model download, cancel, removal | BLOCKED | Needs approval |
| Login item, clear-data confirmations | NOT TESTED this run | Clear History and Delete All Data were tested in 11.4 today |
| Multiple Spaces, desktop wallpapers | NOT TESTED | Would change system settings |

## 4. Dictation timing (Small Q8 unless stated, Simulated audio, TextEdit)

Stop to result = recording stop to transcript ready (app log). Stop to insert = recording stop to "Dictation inserted" (app log).

| Recording | Model | Stop to result | Stop to insert | Word errors | Inserted |
|---|---|---|---|---|---|
| 3.7 s | Small | 0.50 s | 1.07 s | 0 | typed |
| 9.5 s | Small | 0.59 s | 1.14 s | 0 / 24 | typed |
| 9.5 s (after relaunch) | Small | 0.63 s | 1.20 s | 0 / 24 | typed |
| 9.5 s (after relaunch) | Base | 0.27 s | 0.84 s | 0 / 24 | typed |
| 9.4 s (after relaunch) | Turbo Q8 | 2.37 s | 2.90 s | 0 / 24 | typed |
| 15.0 s (limit stop) | Small | 0.78 s | 1.33 s | not scored | typed |
| 24.8 s | Small | 0.97 s | 1.53 s | 0 / 66 | typed |
| 87.8 s | Small | 2.61 s | 3.16 s | 1 / 267 (0.4 %) | typed |

About 0.55 s of each "stop to insert" is after transcription: cleanup, the paste and the 0.5 s clipboard-restore wait. Compared with the existing M4 benchmarks (Small 0.42–0.49 s for 3–11 s clips, Base 0.13–0.16 s, Turbo Q8 2.1–2.2 s), the in-app numbers match. The "2-minute" passage lasted 88 s because `say` speaks quickly. **These are one M4's numbers**; slower Macs will be slower.

## 5. Insertion matrix (new build, Accessibility allowed in every case)

App versions: TextEdit 1.20, Notes 4.13, Safari 26.5.2, Chrome 158.0.8127.88, Terminal 2.15. Same phrase each time. "Restored" = the clipboard held a marker before dictation and held it again afterwards. The frontmost app at the start and at the finish was the target app, except in row 10.

| # | App and control | Accessibility role seen | Result | Clipboard | Log reason when copied | Expected? |
|---|---|---|---|---|---|---|
| 1 | TextEdit document (NSTextView) | AXTextArea | **Typed** at the cursor | restored | | yes |
| 2 | Apple Notes, new note | AXTextArea | **Typed** | restored | | yes |
| 3 | Safari textarea | AXTextArea | **Typed** | restored | | yes |
| 4 | Safari contenteditable | AXTextArea | **Typed** | restored | | yes |
| 4b | Safari text field | AXTextField | **Typed** | restored | | yes |
| 5a | Chrome 158.0.8127.88 (throwaway profile), textarea, contenteditable, text field, **accessibility awake** | AXTextArea / AXTextField | **Typed** 3/3 | restored | | yes |
| 5b | Chrome, fresh window, textarea focused by the page, **accessibility asleep** | none reported | **Copied** 3/3 | text left on clipboard | `Focused element unavailable: AXError -25212` → `Copied instead of pasting: no editable text focus` | **no** (bug 1) |
| 6 | Electron app (Cursor, throwaway profile) | | **BLOCKED** | | Cursor exited without opening a window | |
| 7 | Terminal (window running `cat > /dev/null`) | AXTextArea | **Typed** | restored | | yes |
| 8 | Safari password field | AXSecureTextField | **Copied** | text left on clipboard | `Focus doesn't take text: AXTextField AXSecureTextField` → `no editable text focus`; "Not saved to History: a password field has focus" | yes |
| 9 | Safari page, nothing focused | AXWebArea | **Copied** | text left on clipboard | `Focus doesn't take text: AXWebArea` | yes |
| 10 | TextEdit → switched to Safari mid-recording | | **Copied** | text left on clipboard | `Copied instead of pasting: you switched apps` | yes |

**Classification of 5b:** existing compatibility limitation (bug 1). Reasons: the same text box types once Chrome's accessibility is awake (5a), Accessibility is allowed, and the committed code (`7c17579`, `editableFocus`) also returns nothing on `-25212`. The older build was compared **by code only**. Assistive apps you have installed (for example Wispr Flow) may keep Chrome awake on your Mac, which would explain why this shows up only sometimes. Electron apps (Slack, Cursor, ChatGPT, WhatsApp) use the same Chromium accessibility and are likely affected the same way; that wasn't confirmed here.

## 6. Pill, full screen and glass

| Check | Result |
|---|---|
| Full-screen TextEdit, hold to talk | PASS: on screen and above the app in 90/90 samples, no gaps; live levels, timer, Cancel |
| Full-screen Safari, hands-free | PASS: 90/90; Stop and Cancel buttons, "Hands-free" label |
| Normal Safari, Notes, TextEdit windows | PASS: "Typed into …" with Copy / Undo / Dismiss |
| Clicks outside the capsule | PASS: a click in the panel's transparent margin reached Safari |
| Screen-sharing hide (default on) | PASS: invisible to `screencapture` while on screen |
| Glass look | FAIL, cosmetic (bug 5): over white it is a flat mid-grey capsule; over dark a dark capsule with a thin border. Shadow complete (the cut-off shadow from 25 Nov is gone). The red recording dot is dull and low in contrast |
| Multiple Spaces | NOT TESTED |

Screenshots (test content only) are in the tester's scratch folder: full-screen TextEdit pill (`pill-fs-hold-crop.png`), full-screen Safari pill (`pill-fs-safari2-crop.png`), hidden-from-capture (`pill-hidden-crop.png`). One screenshot that showed one of your own windows was not kept.

## 7. EsyMeet (current scope: 11.0–11.5)

| Check | Result |
|---|---|
| Start, Pause, Resume, Stop | PASS |
| 87 s two-track meeting, 17 lines (9 You, 8 Others) | PASS: 17/17 correct words, right track, time order; the sentence spoken while paused is absent |
| Stop while lines are still being transcribed | PASS: "Transcribing…", then all lines; saved (81 s, 17 lines) |
| Saved meeting, rename, search, export, delete, Delete All Data | PASS in 11.4 earlier today (same code); this run confirmed the save |
| No audio on disk | PASS: no audio files in either data folder; `privacy-check.sh` PASS |
| Dictation after a meeting | PASS: typed into TextEdit |
| Copy button | NOT TESTED (would overwrite your clipboard; same text as the export) |
| **Full-screen app during a meeting** | **FAIL (bug 2):** no EsyType sign of recording. There's no pill for meetings and the menu bar with the red icon is hidden. The macOS microphone dot isn't in screenshots, so whether it shows is unverified |
| Meeting detection | Chrome PASS earlier today; FaceTime NOT TESTED (needs a real call) |
| Real call, Bluetooth, output-device change, human voices | NOT TESTED |

## 8. Privacy and data safety

| Check | Result |
|---|---|
| Audio never saved | PASS. Note: unit tests leave `connections-*/audio.wav` fixtures (text, not audio) in the temp folder (bug 7) |
| Transcripts in the system log | PASS: 5 test phrases searched over 40 min; only matches were the search command itself |
| Network during dictation | PASS: no open sockets for EsyType; `privacy-check.sh` all PASS |
| Clipboard restored after typing | PASS in every typed case |
| Password field | PASS: copied, not typed, not saved to History |
| Microphone released after stop and after meetings | PASS |
| Your data unchanged | PASS: dictionary, notes, snippets, scratchpad identical by SHA-256; History still 140 dictations (last 22:15, before this run); 0 meetings |
| Settings | Two window settings changed through the shared preferences, restored; now identical to the start |

Temporary content left for you to delete (I didn't delete it without asking): an Apple Notes note starting "E2E TEST — remove me.", Safari tabs titled "E2E TEST fields - remove me", a TextEdit window and a Terminal window of test files in the tester's scratch folder.

## 9. Bugs

**High**
1. **Chrome text boxes get "Copied — press ⌘V" instead of typing, when Chrome's accessibility is asleep.** Steps: quit Chrome (or start one with a new profile), open any page with a text box and click into it, dictate. Result: "Copied. Press ⌘V to paste" 3/3; log `Focused element unavailable: AXError -25212`, then `no editable text focus`. The same box types once something has queried Chrome's accessibility tree. Not new in this build (same logic in `7c17579`). Likely the same for Brave, Edge, Arc and Electron apps. **Fixed 2026-11-27 (ADR-36, TESTING.md "Chrome insertion fix"): 4/4 typed in a fresh Chrome.**

**Medium**
2. **No recording indicator for EsyMeet in full-screen apps.** Steps: EsyMeet ▸ Start; switch to any app and choose View ▸ Enter Full Screen. Nothing from EsyType shows that a meeting is being recorded.
3. **Settings ▸ Permissions doesn't list System Audio Recording**, which EsyMeet's "Others" track needs. The only hint is the notice after 30 s of silence.

**Low**
4. **MCP "not sharing" message points to a missing button.** It says to "connect Google Calendar", but without a configured Google client the app shows Google Calendar as "Planned" with no Connect button.
5. **The pill doesn't look like glass,** and its red recording dot has low contrast (§6).
6. **A password field is logged as "no editable text focus",** not as a password. Behaviour is correct; the reason is misleading when you read logs.
7. **Unit tests leave temp folders behind:** 166 `connections-*` folders, each with a fake `audio.wav`, in `$TMPDIR`. Harmless, but it trips audio-file scans.

Test-environment note (not an app bug): running the app with `CFFIXED_USER_HOME` isolates data but not settings; future QA runs must export settings before and restore them after.

## 10. Not tested or blocked (summary)

A human voice and the real microphone (all audio was simulated); Electron apps (Cursor wouldn't start); onboarding; keyboard-only use and real VoiceOver; system theme; Dictionary, Snippets, Style and Use Original in the app (unit tests only); multiple Spaces; model download and removal; Google sign-in and a real MCP client; FaceTime; Bluetooth and output-device changes; meetings longer than 87 s in this run; running the older build side by side.

## 11. Handoff

The newest successful build, `/Users/nikitasomani/projects/EsyType/build/EsyType.app` 0.1.0 (20261126.2220), was launched on your real data and left open on the Dictation page ("Welcome back"; menu bar shows the version and Whisper Small Q8). `/Applications/EsyType.app` was not replaced.
