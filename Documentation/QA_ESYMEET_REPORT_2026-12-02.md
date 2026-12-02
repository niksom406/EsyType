# EsyMeet end-to-end QA, 2026-12-02

Independent test of EsyMeet in the current source. No source code was changed. Run 00:25–00:52, 2 Dec 2026.

**Evidence labels.** *Simulated audio*: speech made by `say` (system voices). "You" is spoken into the Microsoft Teams Audio loopback, used as the microphone. "Others" is played through the MacBook Air speakers and recorded by the system-audio tap. The audio path is real (Core Audio, the real tap, the real Whisper model), but the voices are synthetic. Nothing here proves accuracy on human speech in a real meeting. *Real device*: observed on this Mac. *Unverified*: not observed in this run.

## 1. Environment

| Item | Value |
|---|---|
| Mac | MacBook Air M4 (Mac16,13), 16 GB |
| macOS | 26.5.2 (25F84). The "Others" track needs 14.2 or later, so it is supported |
| App | `build/EsyType.app`, 0.1.0 (20261202.0006), built from the current source (`0798b17` plus uncommitted built-in-names changes). No source file is newer than the binary |
| Active model | Whisper Small Q8_0 (real app: "Local · Small · Metal"; the test copy was pinned with `-modelID small-q8`) |
| Microphone | Default input: MacBook Air Microphone. Test copy: Microsoft Teams Audio (virtual loopback) |
| Output | MacBook Air Speakers (default output and system output) |
| Other devices | iPhone microphone (Continuity). No Bluetooth audio device |
| Free disk | 8.1 GB of 228 GB |
| Microphone permission | Allowed (Settings ▸ Permissions) |
| System Audio Recording permission | Allowed, inferred: the "Others" track recorded the speakers. The app's Permissions pane doesn't show this permission |
| Test data | Isolated home in the scratchpad (`CFFIXED_USER_HOME`), with models linked read-only. Your real History (145 dictations) and 3 meetings were never opened for writing |

## 2. Test matrix

### Build and automated tests
| Check | Result | Evidence |
|---|---|---|
| Full automated test suite (`Scripts/test.sh`) | PASS | 171/171 passed; 5 tests that need special setup were skipped |
| Build of the newest source launches | PASS | Real device |

### EsyMeet UI and workflow
| Check | Result | Evidence |
|---|---|---|
| Opens from the sidebar | PASS | Real device, accessibility tree |
| Explains "You" and "Others" | PASS | "your microphone as “You”, everything the Mac plays as “Others”. Audio isn’t kept." |
| Start, Pause, Resume, Stop | PASS | Simulated audio |
| Start greyed out while the last meeting is still transcribing | PASS | Simulated audio |
| Copy (live transcript), Copy, Copy for AI | NOT TESTED | Skipped so your clipboard wasn't overwritten. Copy for AI uses the same text as the .txt export, which passed |
| Saving and Past meetings | PASS | Simulated audio |
| Search (transcript word, title in a different case, no match) | PASS | Real device |
| Open, Rename | PASS | Real device |
| Delete (confirmation, removes only the chosen meeting) | PASS | Real device |
| Delete is greyed out for the meeting being recorded | PASS | Real device |
| Export .txt / .md | PASS | Real device |
| Empty, recording, paused, transcribing and completed states | PASS | Accessibility tree |
| No-model state | FAIL | Bug M1 |
| Interrupted state (after a force quit) | FAIL | Bug M3: no such state exists |
| Permission-denied state | PASS | Microphone never asked and denied: Start records nothing and shows “Allow the microphone in Settings ▸ Permissions, then start again.” (Real device, follow-up run). Same text for both, no button (L7) |
| Timer (pause left out, VoiceOver label "Recording, 21 seconds") | PASS | Real device |
| Level meters react only to their own source | PASS | Simulated audio (other track stayed at 0%) |
| Transcript labels, timestamps, time order | PASS, with Low notes | Bugs L1, L2 |
| Keyboard navigation | FAIL | Bug M4 |
| VoiceOver labels | PASS (accessibility tree), with Low notes | Bugs L4, L5. Real VoiceOver not run |
| Light and dark theme | BLOCKED | Both launched and the accessibility tree is the same, but macOS refused screen capture in this session, so nothing was checked by eye |
| Recording indicator over full-screen TextEdit, Safari, Notes | NOT APPLICABLE / UNVERIFIED | EsyMeet has no floating pill. Its indicators are the red menu-bar icon (label "EsyType, recording a meeting") and the sidebar label "EsyMeet, recording". The menu bar hides in full screen. Not checked by eye (no screen capture) |

### Two-track audio (all Simulated audio)
| # | Test | Result | Notes |
|---|---|---|---|
| 1 | Microphone only | PASS | "You track test. The blue project is due on Friday." exact, on "You"; "Others" meter stayed at 0% |
| 2 | Mac output only | PASS | "Others track test. The Orange Project is due on Monday." on "Others"; "You" meter stayed at 0% (proper-noun capitals are Whisper's) |
| 3 | Alternating speakers | **FAIL** | 3 of 4 lines right; the first "You" line was deleted as an "echo". Bug H1 |
| 4 | Both tracks at once | PASS | Two overlapping sentences, each on its own track, both word-perfect |
| 5 | 2.5-minute meeting (18 turns, 20 s silence, 40 s monologue) | PASS | 256 words, 2 word errors (0.8%). All 18 turns on the right track, in time order, nothing repeated. Silence gave no text |
| 6 | Pause, resume, speak again | PASS | Speech while paused (both tracks) is missing; times leave the pause out |
| 7 | Stop while still transcribing | PASS | The last sentence arrived 0.8 s after Stop |
| – | 45 s non-stop monologue | PASS | Cut into 5 lines at sentence pauses, no words lost or repeated. The 30 s hard cut wasn't reached (synthetic speech always pauses); unit tests cover it |
| – | Silence not transcribed as invented words | PASS | 20 s of silence plus many silent stretches: no lines |
| – | Unrelated Mac sounds on "Others" | NOT OBSERVED | By design the tap records everything the Mac plays except EsyType, so notification sounds go into "Others". Known limitation from the 11.1 study |
| – | App stays responsive, no crash | PASS | No crash reports in this run |

### Real-world resilience
| Check | Result | Notes |
|---|---|---|
| Microphone never asked | PASS | Test copy with its own bundle ID. Start records nothing and shows the Settings ▸ Permissions message. EsyMeet doesn't ask macOS itself (L7). Real device |
| Microphone permission denied | PASS | Same test copy, macOS prompt answered Don’t Allow. Start records nothing and shows the same message. Real device |
| System Audio Recording denied | BLOCKED | Permission reset twice on the real bundle ID. Both times a person at the Mac clicked Allow 2–4 s after the prompt (tccd: user consent) before the test could answer it. Not retried. The permission ends Allowed, as before. While the prompt is up, Start freezes the window (L8) |
| No speech | PASS | No lines, no invented text |
| No model installed | FAIL | Bug M1 |
| Switch microphone during a meeting | BLOCKED | macOS refuses Teams Audio as a default input (CanBeDefaultDevice = 0), also when wrapped in an aggregate. The only other input is the iPhone’s microphone (Continuity), not used. A run that tried to switch is invalid: the default never changed. With “System default” the MacBook mic was recorded, as expected (Real device) |
| Switch output device during a meeting | PASS | Default output MacBook Speakers → temporary aggregate “QA-Speakers” → MacBook Speakers mid-meeting. All 3 phrases on “Others”, none on “You”, recording never stopped. The reopen count isn’t visible in the app (Unverified). Simulated audio, real devices. Aggregate removed afterwards |
| Bluetooth headphones | BLOCKED | No Bluetooth audio device connected |
| App switch during recording | PASS | TextEdit in front; both tracks kept recording |
| Full-screen Space switch during recording | UNVERIFIED | Both lines were right while TextEdit went full screen, but the Space switch itself wasn't confirmed |
| Quit and relaunch after a meeting | PASS | All saved meetings listed |
| Quit while recording, right after speech | PASS | Last sentence saved; clean exit in 0.9 s; no crash report |
| Force quit (`kill -9`) while recording | PASS for data, FAIL for marking | First line kept; the cut-off sentence was lost (expected). Bug M3 |
| Dictate (hold Right ⌥) while EsyMeet records | PASS with notes | Dictation typed into TextEdit. Bug M2 |
| Start EsyMeet while a dictation is recording | PASS with notes | Both worked. Bug M2 |
| Dictation and meeting fight silently for resources | PASS | Dictation goes first and meeting pieces wait. Nothing was lost or garbled, but the wait isn't explained (M2) |

### Saved meetings and exports
| Check | Result |
|---|---|
| Saves while transcribing (row present 4 s into a meeting, before the force quit) | PASS |
| Force quit keeps the text already transcribed | PASS |
| Force quit marks the meeting as interrupted | FAIL (M3) |
| Past meetings after relaunch | PASS |
| Search, open, rename | PASS |
| Copy, Copy for AI | NOT TESTED (clipboard) |
| Delete one (only the chosen test meeting) | PASS |
| Delete All Data confirmation and result | PASS: 0 meetings, 0 dictations in the test home; models unchanged; your real data unchanged. Bug L3 |
| .txt export | PASS: title, date, length, a "You"/"Others" explanation, `[m:ss] Track: text` lines |
| .md export | PASS: `# title`, date and length, `**Track** m:ss: text` |
| Exports hold only transcript, times, labels and metadata | PASS |

### Privacy and MCP
| Check | Result | Evidence |
|---|---|---|
| No raw audio on disk | PASS | No audio-type files in the test home, temporary folders, app support or caches after a meeting (Real device) |
| Meeting text not in logs | PASS | 9 test phrases searched in 37,977 log lines from EsyType (45 min): 0 hits. Logs show only stages, tracks, lengths |
| No network use during transcription | PASS | `lsof -i` showed no sockets for EsyType while it was recording and transcribing |
| Meetings don't leak into History, Scratchpad, Dictionary, Snippets | PASS | History held only the 2 dictations; no meeting text in any store |
| Clipboard untouched without user action | PASS | Pasteboard change count the same before and after a meeting |
| MCP meeting sharing off by default, with per-meeting consent | NOT APPLICABLE | No MCP meeting sharing exists. `tools/list` offers only `list_upcoming_events` and `get_event`; `list_meetings` is refused as an unknown tool |
| MCP never exposes unshared meetings, audio, tokens or unrelated data | PASS | Only the calendar tools exist, and calendar sharing is off (tool returns "isn’t sharing") |

## 3. Performance (this Mac only, Small Q8, Simulated audio)

| Measure | Result |
|---|---|
| Start pressed to "Recording" on screen | 0.12 s for the press; the page showed Recording within 0.16–0.3 s |
| End of a 3–5 s sentence to its line on screen | 0.3–1.5 s (a piece needs 5 s of audio and a 0.5 s pause before it's sent) |
| Stop to all lines complete | 0.8 s with one piece pending; 0.3 s with none |
| Keeping up with continuous speech | Yes: every line of the 2.5-minute meeting appeared within about 1.5 s of its piece ending, with no backlog |
| Memory | 405–600 MB with the Small model loaded, flat over the run |
| CPU, idle (not recording) | 0.4–0.7% |
| CPU, recording silence, output not yet used | 17–19% |
| CPU, recording silence after any sound has played on the output | **47–58%, sustained for at least 60 s** (Bug H2) |
| CPU, speech plus transcription | 55–58% |
| CPU after Stop | 0.6% |

Measured with `top`, with no accessibility polling during the measurement (polling itself adds load).

## 4. Bugs

### High

**H1 (fixed 2026-12-02, ADR-38; see TESTING.md). Real "You" lines are deleted as echoes when people use similar words.** The echo filter (`MeetingEcho.isEcho`, ADR-33) drops a "You" line when 70% of its words also appear in an "Others" line within ±1 s. It runs even when the microphone can't hear the speakers (loopback, headphones). A reply that repeats the question ("Is the blue project due Friday?" / "Yes, the blue project is due on Friday") can vanish. The page then wrongly says "The microphone hears your speakers, so 1 repeated line was left out."
Repro (Simulated audio): loopback as microphone, Start, say into the microphone "You track test. The blue project is due on Friday.", 1 s later play through the speakers "Others track test. The orange project is due on Monday." Result: only the Others line remains (7 of 10 words match).

**H2 (fixed 2026-12-02: 2% silent, 7–11% with the meter moving). EsyMeet uses about 50% CPU for the whole meeting once the Mac's output is active.** After any sound plays on the output, the system-audio tap keeps delivering (silent) buffers. Each buffer from each track updates the level meters on the main thread. A sample showed the main thread busy about 70% of the time in SwiftUI graph updates and Core Animation commits. In a real call the output is always active, so expect about 50% CPU plus transcription for the whole meeting on a fanless MacBook Air. That means battery and heat.
Repro: Start, play any 1 s sound through the speakers, stay silent, run `top -pid <EsyType>`: 47–58% for at least 60 s (17–19% before the sound, 0.6% after Stop).

### Medium

**M1. With no model, EsyMeet records anyway and loses the audio.** Start works and the timer runs. "Download a speech model in Settings ▸ Models." appears only after the first piece fails (5+ s in), and nothing recorded is kept or transcribed later.
Repro: test home with no models, EsyMeet ▸ Start, speak, wait 8 s.

**M2. Dictation during a meeting is copied into the meeting, and the meeting stalls without explanation.** Both share the microphone, so the dictated sentence also appears as a "You" line. While a dictation is held, meeting transcription waits (dictation first, ADR-32). The page shows "Transcribing…" with Start greyed out and doesn't say why.
Repro: Start a meeting, hold Right ⌥ in TextEdit and dictate. The sentence lands in TextEdit and in the meeting transcript.

**M3. An interrupted meeting isn't marked.** After a force quit the meeting is listed like any other, with the length at its last save. Nothing says the recording was cut short.
Repro: Start, speak one sentence, wait for it, `kill -9` EsyType mid-sentence, relaunch.

**M4. EsyMeet's controls can't be reached by keyboard with default macOS settings.** Tab reaches only the search field. Start, Pause, Stop and the meeting menus need the mouse, or VoiceOver, or macOS keyboard navigation turned on. There are no shortcuts for them.
Repro: open EsyMeet, press Tab repeatedly.

### Low

- **L1.** A line's time is when its audio piece began, not when speech began. Up to 3.3 s early when the track was silent before (e.g. "1:45, You, Perfect…" spoken at 1:49).
- **L2.** One spoken turn can be split into two lines after a long silence on that track ("Six weeks sounds reasonable." / "Who owns the payment provider dependency?").
- **L3.** After Settings ▸ Delete All Data, the EsyMeet page still shows the last transcript with "Saved in Past meetings.", though it was deleted.
- **L4.** Past meetings says "1 lines".
- **L5.** An untitled meeting's VoiceOver label repeats the date: "Meeting, 2 Dec 2026 at 12:41 am, 2 Dec 2026 at 12:41 am · 0:23 · 2 lines".
- **L6.** Settings ▸ Permissions doesn't show System Audio Recording, which "Others" needs.
- **L7.** With the microphone never asked, EsyMeet's Start only says to go to Settings ▸ Permissions; it doesn't ask macOS. The text is the same when denied, and there is no button.
- **L8.** The first Start after a System Audio Recording reset blocks the main thread while the macOS prompt is up (4 s observed, accessibility presses time out). The window doesn't respond until the prompt is answered.

### Medium (follow-up run)

- **M5 (fixed 2026-12-02).** The microphone texts are wrong now that EsyMeet exists. The macOS prompt (`Support/Info.plist` NSMicrophoneUsageDescription) says "EsyType listens only while you're dictating". Settings ▸ Permissions (`SettingsTabs.swift:354`) and onboarding (`OnboardingView.swift:61`) say the same. EsyMeet records the microphone for a whole meeting. Seen in the real prompt during this run.

### Test-harness note (not an app bug)

An isolated home moves EsyType's files but not its settings. `CFFIXED_USER_HOME` doesn't redirect `UserDefaults`, which go through `cfprefsd`. The no-model test copy wrote `modelID = ""` and the last Settings tab into your real settings. Both were restored, and the real settings were compared with the snapshot after every run: identical at the end.

## 5. Missing capabilities and limitations

- No interrupted or partial marker on saved meetings (M3).
- No speaker separation inside "Others"; everyone on the call is one track.
- "Others" records every sound the Mac plays except EsyType, including notifications.
- No audio is kept, so a past meeting can't be replayed or re-transcribed (by design).
- No MCP access to meetings (not a defect; nothing to consent to).
- A pinned microphone stays pinned. Following the system default when it changes mid-meeting is untested (no second default-capable input except the iPhone).
- System Audio Recording denied, Bluetooth, a real call with people, and a human voice are still untested.

## 6. Release recommendation

**Experimental only, as labelled (Beta).** The core works well on this Mac with synthetic voices: tracks, timing, saving, exports and privacy all passed. But H1 silently deletes genuine speech, and H2 costs about half a CPU for the whole meeting. The follow-up run passed the microphone-denied states and an output switch mid-meeting. System Audio denied, a microphone switch, Bluetooth and a real call with human voices are still untested, and M5 makes the macOS prompt understate what EsyMeet does. Private beta after H1, H2 and M5 are fixed and System Audio denied is checked by hand.

## 7. State at the end

- Your real EsyType (`build/EsyType.app` 0.1.0 (20261202.0006)) is open on the EsyMeet page, Small model, nothing recording. For the follow-up run it was quit (idle) and reopened, because the test copy won't run beside it.
- Follow-up run: default input and output are back to MacBook Air Microphone and Speakers, and both temporary aggregate devices are removed. Real System Audio Recording permission: Allowed. The test copy `co.uk.esyai.esytype.qa` keeps a denied-microphone record in macOS privacy settings (tccutil can't find the bundle to reset it), and its settings file `~/Library/Preferences/co.uk.esyai.esytype.qa.plist` is left, because project rules allow deleting only inside EsyType's folder. Both affect only that test ID.
- Your settings are identical to the snapshot taken before the test; your real History and meetings are unchanged.
- Test data stays in the session scratchpad.
- TextEdit autosaved the blank test document to iCloud as `~/Library/Mobile Documents/com~apple~TextEdit/Documents/Untitled.rtf`, created 2 Dec 00:42 and holding two test dictations. It's closed but not deleted, because project rules allow deleting only inside EsyType's own folder.
- No screenshots: macOS refused screen capture for this session (no Screen Recording permission), so all UI evidence is from the accessibility tree.
