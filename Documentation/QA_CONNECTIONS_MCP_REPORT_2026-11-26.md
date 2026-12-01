# QA report: Connections (Google Calendar) and local MCP server, 2026-11-26

**Tester:** Claude Code. This is the same agent that built ADR-30, so the run is not fully independent. Read the bugs with that in mind.
**Scope:** Settings ▸ Connections, the Google Calendar connector, and the `EsyType --mcp` server.
**Source edits:** none. All harnesses, the test home folder and the test keychain lived in a scratch folder and were deleted afterwards.

## 1. Environment and prerequisites

| Item | Value |
|---|---|
| Mac | Mac16,13 (MacBook Air M4), macOS 26.5.2 (25F84) |
| EsyType under test | 0.1.0 (1), **debug** build of the current uncommitted tree (last commit `7c17579`). Bundled as `EsyTypeQA.app` with its own bundle ID, executable name and `HOME`, so it did not touch your data or the other session's EsyType probe. |
| Installed app | `/Applications/EsyType.app` (built 25 Nov 17:47) **does not include this feature** (no `--mcp`), so it was not tested. |
| Google OAuth client | **Absent.** There is no real Desktop OAuth client file. |
| Google account connected | No. There is no test Google account or calendar. |
| MCP clients installed | Claude Code 2.1.330 (CLI, not logged in), Claude Desktop 6.28899.6, Cursor 3.31.15 |
| MCP sharing at start | Off (`mcpShareCalendar` not set in `co.uk.esyai.esytype`) |
| Network | Online, wired `en0`. Not taken offline: other sessions share this Mac. |
| Disk | **2.4 GB free.** No release build was made because of this. |

**Standard suite, separate from E2E:**
- `Scripts/test.sh`: **159/159 passed** in 20.7 s. That includes the 20 tests in `ConnectionsTests`.
- `Scripts/privacy-check.sh`: **8/8 PASS.**

## 2. Test matrix

Evidence types:
- **Obs:** observed in this run on this Mac.
- **Sim:** observed with simulated data, either a hand-written share file or fake Google replies.
- **Unit:** covered only by the automated tests.
- **Code:** source reading only.

Only Obs and Sim rows count as PASS or FAIL.

### Connector UI

| # | Scenario | Result | Evidence |
|---|---|---|---|
| U1 | Pane is reachable at Settings ▸ Connections; the heading reads “Connect your apps” | PASS | Obs: accessibility tree, screenshots |
| U2 | The explanation states what access does and doesn't do (read over the internet, only on open or Refresh, no background sync) | PASS | Obs |
| U3 | **Not configured** state: honest text and *Choose Client File…*, with no Connect button | PASS | Obs: light and dark |
| U4 | **Ready to connect**: with a format-valid client file, Connect appears with a VoiceOver hint | PASS | Obs, after relaunch |
| U5 | **Connecting**: shows “Waiting for you to finish in your browser…” and a Cancel button | PASS | Obs |
| U6 | Cancel returns to Ready, and the loopback listener closes | PASS | Obs: `lsof` shows no listener |
| U7 | **Connected** state, Refresh, the event list, the **Expired** message | BLOCKED | Needs a real OAuth client and test account. An attempt with a fake Keychain item triggered a macOS Keychain password prompt (ad-hoc build), which I pressed **Deny** on. |
| U8 | **Disconnected** state after Disconnect, including the confirmation dialog | BLOCKED | Same as U7. Logic: Unit |
| U9 | Invalid client files (“web” type, garbage, bad client ID) show a specific message | NOT TESTED | My only re-check without a relaunch didn't change the pane, so the result was inconclusive. Unit tests cover the parsing. |
| U10 | Planned rows (Outlook, Gmail, Slack, Notion, Fireflies) read “Planned — not connected”, have no buttons and are read as one row each by VoiceOver | PASS | Obs: accessibility tree |
| U11 | Share switches are disabled with a reason when not connected | PASS (see **H1**) | Obs |
| U12 | VoiceOver labels on controls | PASS with one issue (**L4**) | Obs: accessibility tree |
| U13 | Keyboard focus order, contrast measurement, real VoiceOver speech | NOT TESTED | No keyboard or screen-reader driving in this session |
| U14 | Light and dark appearance | PASS (not-configured state only) | Obs: snapshot renderer |

### Google OAuth

| # | Scenario | Result | Evidence |
|---|---|---|---|
| O1 | Successful consent, then connected | BLOCKED | Needs a Desktop OAuth client and a test account |
| O2 | User cancels or denies consent on Google's page | BLOCKED | Same prerequisite. Denial parsing: Unit |
| O3 | Missing OAuth configuration: Connect isn't offered, no fake success | PASS | Obs |
| O4 | Browser opens Google's authorization page | NOT VERIFIED | The app entered the Waiting state, but I didn't read the Chrome tab. URL and scope: Unit |
| O5 | Requested scope is minimal and read-only (`calendar.events.owned.readonly`) | NOT VERIFIED on Google's consent screen | Unit, Code |
| O6 | Redirect listener binds to 127.0.0.1 only, not the LAN | PASS | Obs: `lsof` shows `127.0.0.1:<port>`; connecting from the LAN IP was refused |
| O7 | Unrelated request (`/favicon.ico`) gets a 404 and doesn't end sign-in | PASS | Obs |
| O8 | Forged redirect with the wrong `state` is refused | PASS (see **L2**) | Obs: “The sign-in reply didn’t match this request…” |
| O9 | Offline connect attempt | NOT TESTED | Couldn't take the shared Mac offline. Unit covers the offline message. |
| O10 | Expired or revoked token | BLOCKED | Unit covers `invalid_grant` leading to reconnect |
| O11 | Connection survives a relaunch only through the Keychain | BLOCKED | Code: tokens are only in a Keychain item |
| O12 | No token, code or secret in logs or preferences | PASS | Obs: no `connections` log lines written; the test strings didn't appear in the logs or the QA preferences |

### Calendar data

| # | Scenario | Result | Evidence |
|---|---|---|---|
| C1 | Real fetch, titles and times in the UI, time zone | BLOCKED | No account |
| C2 | All-day and timed events decode correctly in London, Los Angeles, Kolkata and Auckland | PASS in the app's model, **FAIL in MCP output** (**M2**) | Sim: decoder run under four time zones |
| C3 | Cancelled event is dropped | PASS | Sim |
| C4 | Empty, recurring or malformed API data | Unit only | Recurring events are expanded by Google (`singleEvents=true`) |
| C5 | No background sync | PASS (static) | Obs: the QA app held no network sockets while idle. Code: a fetch happens only on page open or Refresh. |
| C6 | No write to the calendar (edit, delete, RSVP, email) | PASS for MCP; Code for the app | Obs: no write tools. Code: the app only uses GET on the events list. |

### MCP sharing controls (Sim: real server binary, hand-written share file)

| # | Scenario | Result |
|---|---|---|
| M-1 | Sharing off or never connected: every tool returns `isError` with “EsyType isn’t sharing…” | PASS |
| M-2 | Sharing on, defaults: event keys are exactly `id, title, start, end, allDay`, even when the file carries detail fields | PASS |
| M-3 | Details on: location, notes, attendees and meeting link appear | PASS |
| M-4 | Details turned off again: fields are gone on the next call | PASS |
| M-5 | Sharing turned off, so the file is deleted: the **same running server** fails closed on its next call | PASS |
| M-6 | Corrupt share file: fails closed | PASS |
| M-7 | Sign-in gone while sharing was on: sharing should stop | **FAIL (H1)** |
| M-8 | Consent warning before turning on details | PASS (copy only): “These can be private.” |

### Real MCP client

| # | Scenario | Result | Evidence |
|---|---|---|---|
| R1 | The app's Claude Code command is valid | PASS | Obs: ran verbatim in an isolated `CLAUDE_CONFIG_DIR`. Result: “Added stdio MCP server esytype”. |
| R2 | Claude Code launches the server over stdio | PASS | Obs: `claude mcp list` shows “✔ Connected” |
| R3 | Client discovers only the 2 read-only tools | PASS | Obs: session start listed `mcp__esytype__get_event` and `mcp__esytype__list_upcoming_events` |
| R4 | A model-driven session calling the tools | BLOCKED | Standalone CLI is “Not logged in”. I didn't sign in for you. |
| R5 | Claude Desktop and Cursor JSON snippets | PASS (valid JSON, documented shape) | Obs: parsed. Not loaded into either app, to avoid touching your real configs. |
| R6 | Normal, empty, invalid and boundary inputs | PASS with **L3** | Sim: limit 0 or −5 gives 1; 999 gives 20; `"abc"` or 2.5 gives 10. Missing, non-string or 5,000-char IDs return an error without echoing the input. Malformed JSON gives −32700; a batch or a missing `jsonrpc` gives −32600. |
| R7 | No tokens, file paths, logs, database rows, dictations, audio, clipboard, Scratchpad, Dictionary, Snippets or Style data in any output | PASS | Sim: scanned every reply |
| R8 | Can't create, modify, delete, invite, RSVP, message or fetch URLs | PASS | Obs: `create_event` and `delete_event` return −32602; an extra `url` argument is ignored; `resources/*` and `prompts/*` return −32601 |
| R9 | Output is bounded | PASS | Sim: at most 20 events; largest reply 6.3 KB |
| R10 | No network listener | PASS | Obs: the live `--mcp` process held only pipes and files |
| R11 | Fails closed after Disconnect, sharing off or details revoked | PASS when the app updates the file (M-4, M-5); **FAIL when the sign-in is lost another way (H1)** | |
| R12 | Fails closed after quitting EsyType | **No.** The server keeps serving the last snapshot (**M1**). | Obs: the app wasn't running during the raw tests |

### Disconnect and cleanup

| # | Scenario | Result | Evidence |
|---|---|---|---|
| D1 | The confirmation explains what will be removed | PASS (copy) | Code: dialog text matches the behaviour |
| D2 | Keychain item and share file removed, MCP stops, no silent reconnect | BLOCKED in the UI | Unit: Disconnect with revoke failing, and with Keychain failing |
| D3 | A failed remote revoke still removes local access | Unit only | |
| D4 | Only test events removed from the calendar | N/A | No events were created: no account |

### Regression and security

| # | Scenario | Result | Evidence |
|---|---|---|---|
| G1 | Offline dictation still works | NOT TESTED by hand | Another session is using the audio loopback rig. Unit: transcription tests pass. |
| G2 | History, Scratchpad, Dictionary, Snippets, Style, Models and settings unchanged | PASS | Obs: all testing used an isolated home folder. Your real Application Support folder has no share or client file. No calendar item is left in your Keychain and its search list is unchanged. |
| G3 | No Google or network traffic during dictation | Code and privacy check only | Obs: only `ModelStore` and the two Connections files use the network |
| G4 | No crash, hang or stuck spinner | PASS within the UI tested | Obs |
| G5 | Logs reveal no user data or secrets | PASS | Obs |
| G6 | Privacy claims updated | Mostly (**L6**) | Obs and Code |

## 3. Screenshots and output

All in `Documentation/screenshots/qa-2026-11-26-connections/`:
- `connections-not-configured-light.png` and `connections-not-configured-dark.png`.
- `connections-accessibility-tree.txt`: the full VoiceOver-visible tree of the pane.
- `mcp-stdio-probe.txt`: all 25 protocol checks, with non-sensitive E2E output.

Not captured:
- The connected, consent and error states (blocked as above).
- Live window screenshots: `screencapture` lacks Screen Recording permission, so the images come from the app's snapshot renderer.

## 4. Bugs

### High

**H1. Sharing stays on, and can't be turned off, when Google Calendar isn't connected**

> **Fixed 2026-11-26** after this run: sharing turns off and the file is deleted at launch and on page open when there's no sign-in. Re-tested on the isolated copy; see TESTING.md.

Steps (Sim, observed):
1. Sharing and details are on, and `mcp-calendar.json` exists.
2. The Google sign-in disappears without Disconnect. Real triggers: the Keychain item is deleted, or **Deny** is pressed on a Keychain prompt after an ad-hoc rebuild.
3. Launch EsyType and open Settings ▸ Connections.

Expected: sharing stops and the share file is deleted, or the switches stay usable.

Actual:
- The page says “Connect Google Calendar first.”
- Both switches show **on and disabled**.
- “What AI apps can see now” reads “1 upcoming event, titles, times and details, as of 1:25 am.”
- `EsyType --mcp` still returns the event **with its location**.
- The user can't turn sharing off from the UI.

Evidence and cause:
- Accessibility tree: `CheckBox [Share calendar with AI apps] =«1» DISABLED`.
- The server returned `"location":"E2E Room 9"`.
- `CalendarConnection.load()` never calls `updateShare()` when not connected.
- `AppDelegate` deletes the file only when sharing is off.

Frequency: always, in that state.

Impact: a privacy control failure. AI apps keep reading calendar details that the UI implies aren't shared.

### Medium

**M1. AI apps keep the last snapshot after EsyType quits, and after Google access is revoked elsewhere**

Steps: share events, quit EsyType (or revoke access in your Google Account), then call `list_upcoming_events`.

Expected: either sharing stops, or the app clearly says the snapshot outlives it.

Actual:
- Events are served until their end time. A revoke is noticed only at the next Refresh.
- The UI hints at this (“as of …”), but neither the UI nor the README says the snapshot is served while EsyType is closed.

Impact: stale but user-approved data stays readable. This is a product decision: either document it, or have the server ignore snapshots older than, say, 24 hours.

**M2. MCP times are UTC-only, and all-day events show the previous date in UTC+ time zones**

> **Fixed 2026-11-26** after this run: times carry the Mac's offset (`…T00:00:00+05:30`). Unit test plus a `TZ=Asia/Kolkata` run; see TESTING.md.

Steps (Sim): decode an all-day event dated 27 Nov with the Mac in Asia/Kolkata, then read the MCP output.

Expected: AI apps can tell the event is on 27 Nov local time.

Actual:
- The output is `"start":"2026-11-26T18:30:00Z","allDay":true`. Auckland gives `2026-11-26T11:00Z`.
- The UK in summer (BST) gives `…T23:00:00Z` on the previous day.
- Timed events are also UTC-only, with no user time zone in the output.

Impact: AI apps are likely to give the wrong day or time. No privacy impact.

### Low

- **L1. Old snapshot time has no date.** “as of 1:25 am” was shown for a snapshot written a day earlier.
- **L2. Any local process can abort a sign-in in progress** by requesting `http://127.0.0.1:<port>/?state=x`. The message says the reply “was ignored”, but sign-in actually ended. Obs. Impact: nuisance only; no code is accepted.
- **L3. Wrong `limit` types are accepted silently.** `"abc"` or `2.5` gives the default 10 instead of an invalid-arguments error. Obs.
- **L4. VoiceOver can't read the setup snippet.** Its label (“Configuration for Claude Desktop”) replaces the configuration text. The Copy button works around it. Obs: accessibility tree.
- **L5. Delete All Data leaves the Google sign-in, the client file and the AI-app snapshot.** The dialog copy is accurate (it lists only History, Insights, Dictionary, Snippets and Scratchpad), but users may expect “all”. Code.
- **L6. Privacy copy.**
  - Settings and onboarding text is accurate.
  - The README intro still says “no cloud”, and the Dictation home says “It all stays on this Mac.”. Both are true of voice, but broad next to an optional cloud connector.
  - `CLAUDE.md` still says the network is used “only for model and app downloads”.

## 5. Explicit answers

- **Does Google Calendar connect reliably?** Not known. A real sign-in was **BLOCKED** because there's no OAuth client or test account. Everything before Google's consent page works: the Connecting state, Cancel, the loopback-only listener, and rejection of a forged reply.
- **Is it truly read-only?** In the code and in MCP, yes. There is one read-only scope and only `GET` on the events list, and the MCP server has no write tools (observed). Google's consent screen wasn't seen.
- **Does MCP expose only user-approved fields?** Yes, given the share file it's handed (observed). But **H1** shows the approval can get stuck on with no way to turn it off.
- **Can MCP expose dictation or other private EsyType data?** No in this run. It reads one file; History, Scratchpad, Dictionary, Snippets, paths and tokens never appeared; unknown tools, resources and prompts were refused.
- **Does Disconnect remove local access immediately?** The automated tests say yes, including when Google's revoke fails. This wasn't observed in the real UI (blocked). Losing the sign-in by any route other than Disconnect does **not** remove access (H1).
- **Are the privacy statements accurate?** Mostly. Exceptions: H1 makes “Connect Google Calendar first” misleading, M1 isn't disclosed, and L6.

## 6. Release recommendation

**Not ready for private beta for Connections**, until:
1. H1 is fixed.
2. One real Google sign-in, Refresh and Disconnect run passes with a test account.

M2 should be fixed before AI apps rely on dates. The rest of EsyType is unaffected: the full suite and the privacy check pass.

## 7. To unblock the remaining tests

- A Google Cloud **Desktop app** OAuth client JSON, a test Google account added as a test user, and a few `E2E TEST — EsyType` events: one timed, one with details, one all-day and one recurring.
- A signed-in Claude Code CLI, or a Claude Desktop or Cursor profile that can be pointed at a test build.
- A Developer ID or "EsyType Dev" signed build, so the Keychain doesn't prompt after each rebuild.
