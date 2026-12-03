# EsyType QA: real end-to-end test, 2026-11-24

**Recommendation: not ready for private beta** until bugs 1–3 are fixed. Normal dictation into a text field was reliable. The failures are silent loss, an abort on Quit, and typing in Scratchpad.

**Independence:** the tester also wrote much of this app in the same session, so this is not a truly independent review. Two earlier claims of mine are disproved here: that the 860 × 600 minimum size is enforced, and (during this run) that quitting mid-transcription no longer crashes.

Statuses: **PASS** / **FAIL** / **BLOCKED** / **NOT TESTED** / **SIMULATED**. PASS means directly observed in this run.

## 1. Environment and permissions

| Item | Value |
|---|---|
| Mac, macOS | MacBook Air Mac16,13, Apple M4, 16 GB; macOS 26.5.2 (25F84) |
| App | `/Applications/EsyType.app` 0.1.0 (1), universal, SHA-256 `281cc3496cc8…`, identical to `build/EsyType.app`. Built from **uncommitted** changes on top of `7c17579` |
| Signing | Self-signed "EsyType Dev", hardened runtime, signature valid. `spctl`: rejected (not notarised) |
| Models | All 4 installed; recommended model Small Q8_0 |
| Permissions | Microphone, Accessibility, Input Monitoring: all Allowed |
| Disk | 2.8 GB free at the start, fell to 304 MB (swap and other apps' updaters), 6.9 GB after the approved deletion of `.build` |
| Unit tests (separate from UI results) | `Scripts/test.sh`: **122/122 pass**, exit 0, 13.2 s |

**How it was tested**
- **Data isolation:** the same signed binary ran with a separate home folder (`CFFIXED_USER_HOME`) and cloned models, so real data was not used. macOS still shares the *settings*; each was restored.
- **Audio:** synthetic voice only. First 11 dictations: speakers → real microphone. Room speech contaminated some, so later ones used a virtual loopback input ("Microsoft Teams Audio"). Loopback results are **SIMULATED audio** through the real app pipeline. Nothing here proves human-speaker quality.
- **Input:** synthetic HID key and mouse events. **Evidence:** Accessibility read-back, saved files, unified log. No screenshots: Screen Recording isn't allowed.

## 2. Feature matrix

| Area | Result | Evidence / notes |
|---|---|---|
| **A. Start, quit, relaunch** | PASS | 7/7 idle quits `exit(0)`. Dictation worked after a relaunch |
| Menu bar: open, settings, welcome guide, paste last, undo, preview, quit | PASS | Paste Last is disabled until there is a transcript; Undo is not (bug 13) |
| Onboarding, 9 steps | PASS | Run from Welcome Guide. It shows the shortcut but offers **no choice** of one |
| All pages; EsyMeet says "Soon" and "Not built yet" | PASS | |
| **B. General, Shortcuts, Recording, Speech settings** | PASS | Every control changed, stored value checked, restored. Dependent controls disable correctly |
| Open at login; shortcut-conflict message | BLOCKED / NOT TESTED | Login item not approved; no second app to conflict with |
| Microphone test | PASS, see bug 9 | Speech: "Working (-8 dBFS)" |
| Microphone list | **FAIL** | Bug 5 |
| Model choice reaches dictation | PASS | Base used (`base-q8` in the test history); sidebar label stale (bug 7) |
| Model removal and Clear History confirmations | PASS | Shown, cancelled. Nothing removed |
| Model download, cancel, resume, verify errors | BLOCKED | Needs approval |
| Retention | PASS | Back-dated test rows: 30 days kept 44, 7 days removed exactly 2. "Don't keep": NOT TESTED |
| About, licences | PASS | Version, licence texts present |
| Settings panel: open, outside click/Esc | PASS (Esc, close control) / **FAIL** isolation | Bug 6. Outside mouse click not repeated in this run |
| **C. Hold, toggle, double-tap, overlay stop** | PASS | Real mic |
| Esc, overlay cancel | PASS | Nothing typed, no history row |
| Holds of 100, 200, 280 ms | PASS | Discarded |
| Silence (digital) | PASS, SIMULATED | "Mic sends no sound" → "No speech detected" |
| Silence (room) | INCONCLUSIVE | Room wasn't quiet (−28 dBFS); foreign-language text was typed. Repeat in a quiet room |
| Overlay: hold, hands-free, transcribing, typed, copied, undone, error, warnings | PASS | All read live |
| English short, multi-sentence, 30 s | PASS | Every sentence of the 30 s passage in order. Occasional mishearings ("nose" for "notes") |
| Latency, stop → text | PASS | 0.57–0.89 s short, 1.46 s for 30 s |
| Recording limit | PASS | 15 s by launch argument: countdown, stopped, everything typed |
| Hindi, translate, pinned language | PASS, SIMULATED | Routing only: `hi` detected; English translation typed |
| Human voice; Hindi/Marathi quality | BLOCKED | Needs speakers |
| **D. TextEdit, Safari text area, Chrome text area** | PASS | Cursor position, spacing, selection replace, clipboard restored |
| Apple Notes | PASS, 4 of 5 | One cut short at 20:24:40 by a stop my driver didn't send (the owner was at the Mac); 3/3 after |
| Password field | PASS | Copied, never typed. See bug 15 |
| Switch app while recording | PASS 4/4 | Copied, marked Not inserted. 1 of 4 named the wrong source app (the test driver) while a system dialog came up; 3/3 correct after |
| **Nothing editable focused** | **FAIL** | Bug 1 |
| Paste Last (⌃⌘V and menu) | PASS | |
| Undo: key, menu, pill, TextEdit, Safari, Notes | PASS | Refuses after edit, move, wrong app, twice |
| Undo after the 60 s pill window | Differs from the brief | Still undoes when unchanged (one run). The PRD only says the *pill button* lasts 60 s |
| Without Accessibility | BLOCKED | Needs a permission change |
| **E. Dictionary** | PASS | Add, edit, search, disable, delete, conflict icon; whole word only ("foxes" untouched); any vs Hindi-only; built-in names; import preview, reject, no silent overwrite; CSV/JSON export; formula protection |
| Dictionary hints | PASS (nudge only) | Off: "or blood" for "Zorblatt". On: 1 of 2 right |
| Snippets | PASS | Whole, anywhere, multi-line, {date}/{time}/{day} match the Mac, disabled, duplicate, one-word and 4,001-character refusals, import/export, replace only when ticked |
| Style: six styles, per-app rule, Try it | PASS | Formal in TextEdit; Safari unaffected |
| Clean: fillers, repeated words, repeated phrases | PASS | On and off. "ah" is not treated as a filler |
| Clean: punctuation, capitals | Switch PASS; effect SIMULATED | Unit tests only |
| Protected values | PASS | Email, URL, 2.5.1, 3.14, NASA, iPhone, "very very". File paths and code names: NOT TESTED in speech |
| Cleanup before dictionary and snippets | PASS | "quick brown brown fox" → dictionary match |
| History | PASS | Grouping, search, filters, copy, edit, delete, Not inserted, CSV/JSON |
| Scratchpad typing | **FAIL** | Bug 3 |
| Scratchpad search, count, copy, .txt/.md, delete, delete-all confirm | PASS | |
| Insights | PASS | Sums match test data (378 words, 77 wpm, 7 min) |
| Light/dark look, contrast on screen | BLOCKED | No Screen Recording. Setting itself PASS |
| Accessibility labels, sidebar arrow keys | PASS with bugs 6, 14 | Inspection only; VoiceOver and Full Keyboard Access NOT TESTED |
| Minimum window size | **FAIL** | Bug 4 |
| **F. Crashes** | **FAIL** | Bug 2. No hangs or stranded overlays otherwise |
| Microphone released | PASS | Not running when idle, after Esc, after Quit |
| No network | PASS | 0 sockets, 6 samples during the 30 s dictation and after. Wi-Fi left on |
| No transcripts in logs; no audio files | PASS | 12 test phrases, 0 hits in 50,629 lines; no audio files |
| `privacy-check.sh` | PASS | 6/6 |
| File permissions | PASS | Data files 0600 |
| Device change while recording, killed download, corrupt model | NOT TESTED / BLOCKED | |

## 3. Bugs by severity

> **After this report (same day):** bugs 1, 2 and 3 were fixed and re-tested by the same tester; see `TESTING.md` ▸ "QA bugs 1–3 fixed" and ADR-25. Bugs 4–6 followed on 2026-11-25 ("QA bugs 4–6 fixed"), then 7, 11, 12 and 13 ("QA bugs 7, 11, 12, 13 fixed") and 9, 14, 16 and 17 ("QA bugs 9, 14, 16, 17 fixed"), 10, 8 and 15. The findings below describe the build tested. Bug 18 is open. Bug 14 was overstated: the editors' Language pop-ups did have a name.

### High

**1. Dictation reported as typed when nothing could receive it**
- **Steps:** put focus where there's no text field (e.g. click the body of a web page with no inputs). Dictate.
- **Expected:** text left on the clipboard, "Copied" (PRD §5: "text is in history and on the clipboard"). **Actual:** "Typed into Safari", previous clipboard restored, text nowhere on screen; History says inserted.
- **Evidence:** focus was `AXWebArea`; pill, clipboard and history row read back (23:11). Recoverable from History or Paste Last.
- **Frequency:** 7/7 (Safari 3/3, Scratchpad 4/4). **Feature:** insertion fallback. Not shown to be a regression; not covered before.
- **Next diagnostic:** log the role of the focused element the check accepts.

**2. Quitting while transcribing aborts the app and loses the dictation**
- **Steps:** dictate ~15 s, stop, quit within 0.3 s.
- **Expected:** clean exit, transcript kept. **Actual:** SIGABRT; no History row.
- **Evidence:** launchd "exited due to SIGABRT" at 23:13:22, 23:15:39, 23:16:06, 23:16:32. No crash-report file was found.
- **Frequency:** 4/4. Idle quits 0/7. **Feature:** shutdown. Was "NOT TESTED" in the first E2E report, which suspected it.
- **Next diagnostic:** capture a backtrace of the abort.

**3. Scratchpad loses typing after the first letter (default window size)**
- **Steps:** 1120 × 740 window, New note, scroll to the editor, click it, type "abc".
- **Expected:** "abc". **Actual:** "a". The editor jumps from below the list to beside it and focus goes to the window. A second dictation then hits bug 1.
- **Evidence:** editor frame (433, 464, 755 × 352) → (739, −346, 449 × 1022); saved note "a".
- **Frequency:** 3/3 by mouse, also by focus. Not at 1300 wide, nor in a note that already has text. New note doesn't focus the editor either.
- **Feature:** Scratchpad; regresses dictating and typing notes (passed in Phase 6's older single-note page).
- **Next diagnostic:** compare the layout chosen for an empty and a one-letter note.

### Medium

**4. Minimum window size isn't enforced.** Drag the corner inwards: 501 × 301, 401 × 251, 401 × 251 (3/3), and the sidebar moves off-screen. Expected 860 × 600. Regression from the 2026-11-23 lag fix. *Next:* read `contentMinSize` at run time.

**5. Microphone list shows an internal device** `CADefaultDeviceAggregate-<pid>`. Absent before the first recording, present in every list after (2/2). *Next:* check its transport type and "private" flag.

**6. Settings panel doesn't isolate the page behind it.** Background controls stay exposed and can be pressed through accessibility while the panel is open (every attempt). *Next:* repeat with VoiceOver.

### Low

7. Sidebar engine label stays "Small" after choosing another model until the page changes (3/3).
8. Light-theme caption text is 4.23:1 and 4.07:1; the PRD asks for 4.5:1 (calculated from shipped colours).
9. Microphone test said "Working (-44 dBFS)" with no test speech (once; room not controlled).
10. Deleting a History row has no confirmation or undo, unlike the other pages (once).
11. Wording: snippet import says "Already in your dictionary"; "the 1 existing entries"; "1 words".
12. A malformed `.json` import gives a CSV column error (once).
13. Undo Last Dictation is enabled with nothing to undo.
14. Text fields are named only by their placeholder; the Language pop-ups in the Dictionary and Snippet editors have no name.
15. Dictating at a password field saves the text to History and leaves it on the clipboard. Safe from typing; privacy decision needed.
16. No space is added when dictating directly before a word ("middle.BEFORE", once).
17. Each New note leaves an empty saved note.
18. One SwiftUI "laid out reentrantly" fault in the log (20:09:17); effect not seen.

## 4. Blocked or unverified, and what's needed

| Item | Needed |
|---|---|
| Human voice; Hindi and Marathi quality | Speakers (sentences given to the owner) |
| Room silence | A quiet room |
| Without Accessibility; permission flows | Approval to change permissions |
| Open at login; model download/cancel/resume/removal | Approval |
| Wi-Fi off | Approval |
| Appearance on screen | Screen Recording permission, or the owner's eyes |
| Device change mid-recording | A second real input |
| VoiceOver, Full Keyboard Access, Intel, macOS 14–15 | A session or hardware |

## 5. Compared with earlier reports

| Earlier | Now |
|---|---|
| TextEdit 5/5, Notes 1/1, Safari 1/1 | Holds; Chrome added |
| Quit with a model loaded fixed | Holds when idle (0/7 aborts) |
| Quit during transcription NOT TESTED | **FAIL 4/4** |
| ⌃⌘V NOT TESTED | PASS |
| Unreproduced "no editable text focus" fallback | Not seen; the opposite fault (bug 1) is |
| Imports, exports, {date}, History edit, Not inserted: not tested | PASS (own fixtures; no genuine Windows export available) |
| Minimum size 860 × 600 (docs) | **FAIL** (regression) |
| Scratchpad dictation saved (Phase 6) | First saved; second lost (**regression**) |
| Contrast "≥ 4.5:1" | Status text passed before; caption text fails in light |

## 6. Cleanup record

**Removed:** the isolated home (over 90 test dictations, dictionary, snippets, notes, exports, cloned models), fixtures, the TextEdit test document, two Safari test tabs, the test note in Notes, and, with the owner's approval, `.build` (1.3 GB).

**Left untouched, verified:** History (129 rows), dictionary, snippets, notes, Insights and the model registry have the same checksums as before; the models have the same sizes and dates. Settings are identical (10 keys). No test files in Downloads. No source, test or script file changed. EsyType is running again on the real data, with its window open.

**Not fully undone**
- **Clipboard text lost:** one driver run stopped before restoring it. The clipboard was left empty.
- The test driver keeps the permission to control Notes that the owner allowed (System Settings ▸ Privacy & Security ▸ Automation).
- The deleted test note is probably in Notes ▸ Recently Deleted.
- Up to two "E2E-TEST" Chrome tabs couldn't be found to close.
- Between 20:01 and 23:13 the saved microphone was the loopback device and TextEdit had a test Style rule. Both restored.
- One run picked up speech in the room. It was deleted with the isolated data but appears in this session's tool output; it isn't quoted here.
- The two-key `EsyType` settings domain comes from earlier development snapshots, not this test; left alone.
