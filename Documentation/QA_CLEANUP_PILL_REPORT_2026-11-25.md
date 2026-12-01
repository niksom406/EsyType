# EsyType QA: Text Cleanup and the recording pill, 2026-11-25

**Direct answers**
- **Is Text Cleanup safe enough for beta?** Not yet. It can silently drop real content: "The password is Alpha Alpha Bravo." was typed as "The password is Alpha Bravo." through the real microphone, 2 of 2 times.
- **Does the pill reliably stay above full-screen apps?** Yes in this run: visible and in front in every sample over full-screen TextEdit, Safari, Notes and Dictionary, push-to-talk and hands-free. No High layering bug found.
- **Does it look like convincing macOS glass?** No. It is blurred, but reads as a flat grey capsule, worst over white windows in the dark theme, and its shadow is cut off in a straight line.
- **Highest-priority fix before wider beta:** stop Repeated words / Repeated phrases from removing spelled-out letters, code words, names and digits (bug 1).

**Independence:** the tester (Claude) also wrote much of this app, so this is not a truly independent review. **No source was edited during this run.** Nothing here proves human-voice quality: every spoken test used synthetic voices.

Labels: **PASS / FAIL / BLOCKED / NOT TESTED / SIMULATED**. "Real mic" = speakers into the MacBook microphone, real hotkeys, real insertion. "Loopback" = the same app fed through a virtual audio device (SIMULATED audio). "Exact text" = the app's unmodified `TextCleanup.swift` compiled on its own (SIMULATED).

## 1. Environment

| Item | Value |
|---|---|
| Mac | MacBook Air M4 (Mac16,13), 16 GB, macOS 26.5.2 (25F84), built-in 2880×1864 display, system appearance Dark, Dock on the left |
| App | EsyType 0.1.0 (1), SHA-256 `156d362d41da…` (same binary in `/Applications` and `build/`), uncommitted work on `7c17579`, self-signed, not notarised |
| Isolation | Separate home folder with cloned models; settings are shared by macOS and were restored |
| Model | Whisper Small Q8_0 (Metal), language Auto |
| Permissions | Microphone, Accessibility, Input Monitoring allowed (hold key, hotkey, insertion all worked) |
| Disk, swap | 1.8–3.8 GB free; swap 7.5 of 9.2 GB used |
| Screenshots | Taken after the owner allowed Screen Recording; only test backdrops and test documents are kept |

## 2. Text Cleanup

### 2.1 Examples from the brief (exact text)

All of these **PASS**: "Um, I think we should start." · "Uh-oh, …" kept · umbrella, summer kept · "I I think the the report is ready." · very very good · bye bye · no no no · 4 4 2 · Hindi and Marathi doubles · "I think, I think we should send the report." · rhetoric "never give up, never give up" echo · `hello ,world` · `https://example.com/a_b?x=1` · `me@example.com.` · `src/main.swift` · `version 2.0.1` · `3.14` · missing spaces · repeated punctuation · paragraphs and line breaks · sentence and line starts · iPhone, macOS, NASA, EsyType.
**FAIL:** `Wait... really?!` becomes `Wait... Really?!` (bug 8).

### 2.2 Real dictation (all five rules on unless said)

| Said | Raw text (all rules off) | Typed | Result |
|---|---|---|---|
| Um, I think we should start. | Um, I think we should start. | I think we should start. | PASS (loopback; real mic, hold and hands-free) |
| I think, I think we should send the report. | I think, I think we should send the report. | I think we should send the report. | PASS (both) |
| That is very very good. | same | same | PASS (both) |
| No no no, please stop. | No, no, no. Please stop. | same | PASS (loopback) |
| Bye bye, see you tomorrow. | Bye-bye. See you tomorrow. | same | PASS (loopback) |
| Uh-oh, that did not work. | Uh-oh … (loopback); **Oh …** (real mic: the engine's own reading) | same as raw | PASS for cleanup |
| The password is alpha alpha bravo. | The password is Alpha Alpha Bravo. | The password is **Alpha Bravo**. | **FAIL** (loopback; real mic 2 of 2) |
| New York New York is a famous song. | New York, New York is a famous song. | **New York is a famous song.** | **FAIL** (loopback; real mic 2 of 2) |
| We should, uh, leave at noon. | We should, ah, leave at noon. | unchanged | PASS ("ah" isn't in the list) |
| My iPhone … macOS … NASA | same | same | PASS (both) |
| Bus routes 4 4 2; code one two one two three | 442; 12123 | same | PASS (the engine joins digits) |
| We shall fight on the beaches, we shall fight … | two sentences | same | PASS |
| धीरे धीरे / जल्दी जल्दी (Lekha) | doubles present | doubles kept | PASS (loopback) |
| Marathi हळू हळू (Hindi voice) | heard as English "Hello, hello…" | kept | BLOCKED: no Marathi voice; cleanup kept it |

### 2.3 Exact-text matrix: failures

| Input (rules) | Actual | Expected | Severity |
|---|---|---|---|
| The password is alpha alpha bravo. (ALL) | …alpha bravo. | unchanged | High |
| Spell it A A R O N. (ALL) | Spell it A R O N. | unchanged | High |
| Call 555 1212 555 1212 now. (ALL) | Call 555 1212 now. | unchanged | High |
| The code is one two one two three. (ALL) | The code is one two three. | unchanged | High |
| 1 2 1 2 5 · nine eight nine eight seven six (ALL) | 1 2 5 · nine eight seven six | unchanged | High |
| New York New York is big. · Bora Bora · Duran Duran · Walla Walla | one copy | unchanged | Medium |
| Press tab tab enter. | Press tab enter. | unchanged | Medium |
| dim sum sum · had/did did · her her · are are · big big · nice nice | one copy | unchanged | Low (documented limit) |
| We shall fight, we shall fight on the beaches. · I have a dream, I have a dream today. | one copy | unchanged | Medium (documented limit) |
| धीरे धीरे चलो। with the language misdetected as English | धीरे चलो। | unchanged | Medium |
| `array[0] = 1` · see [1] and [note] · the list is [a, b] | brackets and contents deleted | unchanged | High (also with every rule **off**) |
| file.TXT and Main.Swift | File. TXT and Main. Swift | File.TXT and Main.Swift | Medium |
| The ERM system · The UM campus | acronym deleted | unchanged | Medium |
| She said "um" twice. · Um? What do you mean? | `""` · `? What…` | unchanged · What do you mean? | Low |
| Uh oh, that was unexpected. | Oh, that was… | unchanged | Low |
| We should, uh, leave at noon. | We should, leave at noon. | no stray comma | Medium |
| I am ok :) thanks · `:) hello` | ok:) · `) hello` | unchanged | Low |
| 10 : 45 | 10: 45 | unchanged | Low |
| (hello ) world · Dr.Smith · e.g.this · 2026.We | unchanged | spacing fixed | Low |
| A.I. is here (C) | A.I. Is here | unchanged | Low |
| wait... what (C) | Wait... What | Wait... what | Low |
| item i and ii · phase i (C) | I | i | Low |
| "yes." after a quote, (hello), - item one (C) | not capitalised | capitalised | Low (documented) |
| key:value ,next (ALL) | Key:value | key:value | Low |

Totals: 135 passes, 61 failures across the 196 exact-text checks (several failures are limits already written in `STAGE_4_TEST_REPORT.md`).
Not idempotent: "1 2 1 2 1 2 5" becomes shorter every time it is cleaned.
The Style page promises "Links, emails, code and **numbers** are never changed" and "Keeps … numbers"; the rows above contradict that.

### 2.4 Switches

Driven with the real switches on the Style page, each checked against the saved setting, loopback audio.

| Switches | "Um, I think…" | "I think, I think…" | Result |
|---|---|---|---|
| All off | kept | kept | PASS for speech. FAIL for exact text: bracketed text and edge spaces are still removed |
| Fillers only | removed | kept | PASS |
| Repeated words only | kept | kept (Alpha Alpha → Alpha) | PASS (scope), FAIL (content) |
| Repeated phrases only | kept | removed | PASS |
| Punctuation only / Capitals only | kept | kept | PASS |
| "Try it" box on the same page | shows Style only; cleanup never applied | | FAIL (bug 7) |

### 2.5 Combined flow: PASS

Temporary correction "zebra code → E2E-TEST ZebraCode", correction "green marker → E2E the the gonna", snippet "my sign off → E2E-TEST um, the the zebra code gonna", Style Formal.
Typed: "I think I am going to use E2E-TEST ZebraCode and E2E the the gonna. E2E-TEST um, the the zebra code gonna." The order is Clean, Style, Dictionary, Snippets; dictionary and snippet text is never cleaned or restyled. History keeps the unexpanded sentence (by design). Checked again with Formal + Clean off, and Custom + Clean on/off.

## 3. Pill: behaviour and layering

Evidence per run: 36–106 samples of the window server's on-screen list (pill present, in front of the app's windows, gaps), Accessibility, real mouse clicks, real insertion. Pixels: screenshots for TextEdit and Safari.

| State | Normal window | Full screen | Result |
|---|---|---|---|
| Push to talk | 61/61 in front, typed | TextEdit 66/66, Safari 62/62, Notes 55/55 and 57/57, Dictionary 60/60 | PASS |
| Hands-free | typed | TextEdit 82/82, Safari 79/79, Notes 73/73, Dictionary 68/68 | PASS |
| Stop, real click | typed, target keeps focus | all four apps | PASS |
| Cancel, real click | hidden, nothing typed | all four apps | PASS |
| Undo, real click | text removed, focus kept | TextEdit, Safari, Notes | PASS |
| Dismiss, real click | hidden | – | PASS |
| Esc (hold and hands-free) | hidden, nothing typed | – | PASS |
| Transcribing | shown, cancellable | shown | PASS |
| Copied | shown 1.6 s | Dictionary (no field focused) | PASS |
| No speech | shown 2.4 s | – | PASS |
| Typed, 60 s | hides at 60 s | – | PASS for one; **FAIL** for two in a row (bug 4) |
| Clicks outside the capsule | reach the window below (11 of 11 points) | – | PASS |
| Switch app mid-recording | copied, not typed elsewhere | – | PASS |
| Space switches mid-recording (full screen → desktop, desktop → full screen and back, full screen → full screen) | – | 72/72, 106/106, 91/91 on screen, no gaps; never typed into the wrong app | PASS |
| Leave / enter full screen mid-recording | – | typed; on screen 96/96 and 95/95. While leaving, 6 of 30 samples had TextEdit's moving window in front (system animation) | PASS |
| First dictation after a background launch, in full screen | – | 69/69 | PASS |
| Quit, force quit, relaunch mid-recording | pill gone, not back after relaunch; database OK | – | PASS |
| EsyType hidden (Cmd-H), then dictate | pill shown, typed; **main window reappears** | – | FAIL, Low (bug 9) |
| Full-screen Chrome | – | Chrome refused Accessibility and the shortcut | BLOCKED |
| Second display, video or presentation full screen, VoiceOver, Reduce Transparency, Increase Contrast | – | – | NOT TESTED |

Tool mistakes found and discounted: a missed hold after Esc (my tool never released the key), and an "Undo doesn't work" (my tool clicked the wrong place). Both were repeated correctly and passed. One Notes run was interrupted by someone using the Mac and was repeated. One unscripted dictation was made by someone at 16:18; its text isn't quoted or counted.

## 4. Pill: visual review

![Annotated screenshots](screenshots/qa-2026-11-25/pill-annotated.png)

The concern is **confirmed**. All states were captured in light and dark over white, black, grey and colour, and during real recordings in full-screen TextEdit and Safari ([folder](screenshots/qa-2026-11-25/)).

| Finding | Measured | Severity |
|---|---|---|
| Dark pill over white is a flat grey slab | fill #636366; texture inside 0.125–0.132 against a 0–0.70 backdrop | Medium |
| Its text and bars miss contrast | labels 4.4:1 (needs 4.5), active bars 3.0:1, quiet bars 2.7:1 (needs 3) | Medium |
| Light pill over white is grey, not frosted white | #E4E3E3, darker towards the bottom | Medium |
| Shadow cut off in a straight line above and below | #E9E9E9 to #FFFFFF in one step at the window's edge | Medium |
| No depth cues in dark: 14% edge, sheen invisible over light windows | screenshots 1, 6 | Low |
| Recording dot fades to 1.4:1 at the low point of its pulse | all themes | Low |
| Off centre by 26 pt in full screen when the Dock is on the left | x centre 747 of 720 | Low |
| Blur itself works | colour comes through, text behind doesn't | PASS |
| Level bars, state dots, buttons, text layout | consistent in every state | PASS |

**Likely causes**
1. The 28% black shadow is drawn behind a translucent capsule, so it shows through and greys the glass.
2. The tint (`Brand.glass`) is *behind* the material, so it dirties the blur instead of tinting the surface.
3. The window is 96 pt tall for a 44 pt capsule: room for 26 pt of a shadow that needs about 50.
4. `.ultraThinMaterial` is neutral grey; nothing keeps the dark pill dark over white.

**Recommendation (no code changed):** one dark tint *over* the blur, strong enough for 4.5:1 over white; the shadow only outside the capsule; a taller window; a clearer light edge; a minimum dot opacity; centre on the screen in full screen.

## 5. Bugs

| # | Severity | Bug | Repro |
|---|---|---|---|
| 1 | **High** | Repeated words/phrases delete real content: code words, spelled letters, digits, names | Both rules on; say "The password is alpha alpha bravo." Raw "Alpha Alpha Bravo", typed "Alpha Bravo" |
| 2 | **High** | Text in square brackets is always deleted, even with every rule off (`array[0]` → `array`) | Exact text; any rules. Only speech-engine tags should go |
| 3 | Medium | Style page promises code and numbers are never changed; bugs 1 and 2 break that | Read the card, then bug 1 |
| 4 | Medium | The typed pill and its Undo button vanish early: an earlier dictation's 60 s timer hides the later pill | Dictate into the same app twice, 45 s apart: hidden 5 s after the second |
| 5 | Medium | Stray comma after a mid-sentence filler; acronyms ERM and UM deleted | Exact text, Fillers |
| 6 | Medium | Pill look and contrast (section 4) | Light or dark pill over a white window |
| 7 | Medium | "Try it" no longer applies Clean (it did in Stage 4), so cleanup can't be previewed | Style ▸ Try it ▸ "Um, I I think" stays as typed |
| 8 | Low | A capital after "..."; "i" in lists and "phase i"; "A.I. Is"; file names with capital extensions split | Exact text |
| 9 | Low | Dictating while EsyType is hidden brings its main window back | Cmd-H, then dictate |
| 10 | Low | Pill 26 pt off centre in full screen with a side Dock | Dock left, any full-screen app |
| 11 | Low | Unclear audio can take long: 5.6 s of near silence took 12.0 s, pill on "Transcribing…" | Seen once with quiet audio (and once, 7.6 s, unscripted); cancellable |

No Critical bug.

## 6. Restoration

Verified identical to before: settings, dictionary, snippets, notes, Insights, History (132 rows, same checksum), all four models. Test document, test pages, test data folder and test apps removed or closed. The test note is in Notes ▸ Recently Deleted (with one from the first QA run). No permission was changed by the tester.

## 7. Not tested

Human voices (synthetic only); Marathi speech; full-screen Chrome; second display; video or slideshow full screen; VoiceOver; Reduce Transparency and Increase Contrast; a long recording in full screen; screen sharing with the pill hidden.

## 8. After this run

The owner then asked for the Windows handover to be synced (ADR-27). That work also fixed bugs **4, 6, 7, 9 and 10** (re-tested, see `TESTING.md`). Bugs **1, 2, 3, 5 and 8** were fixed afterwards (ADR-28, re-tested in `TESTING.md`), except the missing space in "Dr.Smith" and "e.g.this". **Bug 11 is still open**. The results above describe the build tested, not the new one.
Also seen later: VoiceOver's "selected" is reported for Settings ▸ Permissions as well as the chosen section (Low, also in the old build).
