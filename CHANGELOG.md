# Changelog

All notable changes to EsyType are documented here. Format: Keep a Changelog. Versioning: SemVer.

## [Unreleased]

## [0.7.4] - 2026-12-13

### Changed
- **App icon, as in the EsyType for Windows README:** nine thick bars in amber, white and blue on a black tile (0.7.3 had used Windows' thinner 15-bar variant by mistake). README logo too.
- **Settings, as on Windows:** each card's title is inside the card. Shortcuts has a **Shortcuts** card (Start / stop, Undo last dictation, Paste last again, "Esc always cancels a dictation") and a **One key** card (Push to talk on one key, Double-tap for hands-free). Recording's first card is **Microphone**; Speech has **Language** and a **Text** card pointing to Style; Permissions has a titled card; General lists About you before Startup. History & Privacy opens with "Nothing leaves this Mac." The Mac-only parts (Connections, screen sharing, typing speed) stay.

## [0.7.3] - 2026-12-13

### Changed
- **New app icon, the same as EsyType for Windows:** a black rounded tile with thin bars in the recording pill's colours (amber, white, blue), fading towards the edges. Small sizes get fewer, thicker bars so they stay sharp. Drawn by `Scripts/make-icon.swift`; the README logo uses it too.

## [0.7.2] - 2026-12-13

### Changed
- **Dictation page, as on Windows:** the banner is as tall as your numbers beside it, with its words and wave centred, and the wave now shows whenever the banner is about 450 pt wide or more (it was hidden in a normal-sized window). The numbers card ends with **Your words** ("14 in your dictionary · 3 snippets"), which opens Dictionary.

### Added
- **Help & contact ▸ Email instead:** opens a new email to info@esyai.co.uk in your mail app with your message and, for a problem, the problem report, for you to send. For when sending through the website does not work.

### Not ported
- EsyType for Windows 0.14.0 keeps a dictation's recording on disk for Try again. On the Mac audio is still never written to disk (ADR-44, owner's choice).

## [0.7.1] - 2026-12-12

### Changed
- **Dictation page:** your numbers stay on the right at every window size, as in a full-screen window, instead of dropping below the banner. When the window is narrow, the banner hides its wave to make room.

## [0.7.0] - 2026-12-12

The rest of EsyType for Windows 0.12.0–0.13.2, and the pill over full-screen apps.

### Fixed
- **Pill over full-screen apps:** the recording pill and the "Meeting finished?" prompt now sit above everything on screen (screen-saver level), so an app's own always-on-top windows can no longer cover them.

### Added
- **Glow behind the window:** soft blue at the top left and amber at the bottom right, in dark and light; the see-through sidebar and cards pick it up.
- **Program logos on the Dictation page:** each recent dictation ends with the program's name and icon, read from the app on this Mac (nothing downloaded); a program without an icon shows its first letter.

### Changed
- **History:** All, Today and This week are one control, set apart from the program filters, which have bigger logos.
- **Insights:** "This week" is a list of the days so far with bars and numbers; the average sits beside the chart; the last day on the chart says Today.
- **Style:** each app shows its everyday name with its identifier below, and you can search by either; an app without an icon shows its first letter.
- **Easier to read:** the faintest text and the red are a little lighter in dark mode.

## [0.6.0] - 2026-12-10

A sidebar you can hide, a theme picker with icons and larger glass switches, as in EsyType for Windows after 0.11.0.

### Added
- **Hide sidebar:** a button beside the wordmark shrinks the sidebar to icons (names as tooltips and for VoiceOver; the engine capsule becomes its green dot). Show sidebar brings it back. Remembered between launches; it slides in 0.26 s, or switches at once with Reduce Motion.

### Changed
- **Theme picker** with a monitor, moon and sun beside Follow Mac, Dark and Light, and a raised glass chip for the choice (white in light mode), in Settings ▸ General and the welcome guide's "Light or dark?" step.
- **Switches** are 52 × 30 pt with a 32 × 24 pt glass knob.
- **Sidebar** labels 15 pt, icons 17 pt, rows 40 pt tall.

## [0.5.0] - 2026-12-10

A new look, as in EsyType for Windows 0.11.0 (ADR-43): black and white like esyai.co.uk, lit by the wave. The recording pill and the meeting prompts are unchanged.

### Changed
- **Black and white, lit by the wave.** Violet is gone. Buttons, menus and text are black and white; the wave's blue and amber mark what is on or counted: switches, the selected page's icon, the Insights chart, the activity grid, the This week bars and new small meters beside your numbers.
- **Switches** are glass capsules on a blue-to-amber track. The selected sidebar row and Settings section are glass rows instead of solid purple.
- **Titles in Instrument Serif italic**, the website's display face (already bundled, SIL Open Font License). Labels are in sentence case: no more capital-letter labels.
- **Dictation** greets you with the date beside it. Numbers are written in full (17,280, not 17k) with a weekly meter, speaking against typing speed, and the streak; then Dictionary words and Snippets.
- **The page banners** are a dark stage with the wave's blue and amber as soft light, instead of a purple wash, with one italic title.
- **Insights:** one strip of four figures, each with a meter; words per day as bars in blue and amber with today brightest; "Average" written out.
- **History:** one Export menu (CSV, JSON), Delete all as quiet red text, and the search field says just "Search".
- **Sidebar** 240 pt; the engine status is a glass capsule with a soft green dot.
- README screenshots redrawn from the app.

## [0.4.0] - 2026-12-10

Write to EsyAI from the app, with a problem report you can see first (from Windows 0.10.0).

### Added
- 2026-12-10 (ADR-42): **Help & contact** (sidebar, and Settings ▸ Help & contact): report a problem, ask a question or suggest an idea. Sent only when you press Send, through the EsyAI website (`esyai.co.uk/api/contact`, the same fields as its own Contact page), to info@esyai.co.uk. The reply comes to the email you give.
- **Problem report:** EsyType's version, macOS, the chip, memory, speech model, main settings and EsyType's recent error messages. Never dictations, meetings, notes, paths or device names. Included with "Report a problem" if you leave it ticked; **See what is in it** shows it first; **Copy problem report** copies it.
- EsyType keeps a short local log of its own error messages (`problems.log`, the last 50, readable only by you) for the report: what the pill showed as an error, and meetings that couldn't start or transcribe. Your home folder and audio device names are taken out of each line before it is written. **Delete all EsyType data** deletes it too.

## [0.3.0] - 2026-12-10

EsyType tells you when a newer version is out, with a Download button. It never installs anything by itself (from Windows 0.9.0).

### Added
- 2026-12-10 (ADR-42): **Update notification.** About a minute after launch, then once a day, EsyType reads `download/latest.json` (a version number only) from the GitHub repository. When a newer version is out: **Dictation page** banner "EsyType 0.x is available" with **Download** (opens the .dmg link in your browser), **What's new** (the release page) and **Not now** (hidden until the next version); **menu-bar menu** "Download EsyType 0.x". Offline or a bad file: nothing is shown and it tries again the next day.
- **Settings ▸ About:** a **Check for updates** switch (on by default, owner decision) and **Check now**.

### Changed
- Settings ▸ History & Privacy ▸ Internet use, About and the README say EsyType checks for updates. `Scripts/privacy-check.sh` allows `UpdateCheck.swift` to use the network.

## [0.2.0] - 2026-12-10

EsyMeet asks “Meeting finished?” and stops by itself, no more gibberish from room noise, and the fixes from the production readiness audit. Published as the GitHub release v0.2.0 with `EsyType-0.2.0.dmg`.

### Added
- 2026-12-10 (from Windows 0.8.0): **When a meeting ends** in Settings ▸ Meetings: switch “Meeting finished?” off, and choose how long no one speaks before it asks (1, 2, 3, 5 or 10 minutes; 3 by default). The countdown is now in the same card.
- 2026-12-05 (ADR-41): **"Meeting finished?"** While EsyMeet records, it asks when the call ends or when no one has spoken for 3 minutes. **Stop transcription** fills up over a countdown and then stops the meeting like Stop; **Not finished** carries on. Set the countdown in Settings ▸ Meetings: 5, 10, 15 (default), 30 or 60 seconds, or a custom time. The countdown waits while the pointer is over the card.

### Changed
- 2026-12-05: the meeting prompts now appear at the top centre of the screen instead of the top right, as one-row pills like the recording pill and the Windows app: **Start transcription** / **Not now**, and **Stop transcription** (fills with the wave's colours as the countdown runs) / **Not finished**. The Settings ▸ General preview shows the new look.

### Fixed
- 2026-12-04 (ADR-40): EsyMeet no longer writes gibberish for room noise ("ʻᵕᵕᵕᵕ", random scripts) or repeats "Welcome to EsyType". A meeting piece is transcribed only when it holds speech, text Whisper is unsure of is left out, and meeting pieces are no longer prompted with the app's starter sentence. Dictation is unchanged.
- 2026-12-03 (production readiness audit): deleted dictations and meetings no longer stay readable in `history.sqlite-wal`. Delete, Clear History, Delete All Data and Keep history trimming now reset the WAL file, and the database zeroes deleted text (`secure_delete`). Text deleted before this version may remain in unused database space until SQLite reuses it.
- 2026-12-03 (audit, EsyMeet QA M1): EsyMeet won't start without a speech model; it says to download one instead of recording audio it can't transcribe.
- 2026-12-03 (audit): the microphone's name is no longer written to the system log in readable form; the last dictation's text is no longer kept in memory for Insights; 2 Swift 6 concurrency warnings fixed.
- 2026-12-03: the release `.sha256` file names just the .dmg (it said `build/EsyType-<version>.dmg`), so `shasum -a 256 -c` works next to the download. Takes effect from the next release.
- 2026-12-02 (EsyMeet QA H1, ADR-38): EsyMeet no longer deletes your own lines as "echoes" when you use the same words as the other side. A line is left out only when its words match **and** the microphone's loudness followed the speakers'. That rules out headphones, a virtual microphone and a reply that repeats the question.
- 2026-12-02 (EsyMeet QA H2): EsyMeet used about 50% CPU for a whole meeting once the Mac had played any sound. The level meters now redraw at most 10 times a second, only themselves, and not at all during silence. Measured: 2% while silent, 7–11% while the meter moves.
- 2026-12-02 (EsyMeet QA M5): the microphone prompt, Settings ▸ Permissions and onboarding now say EsyType also listens while transcribing a meeting you started, not only while dictating.

## [0.1.3] - 2026-12-03 and earlier

### Added
- 2026-12-02: built-in names also catch **Grok** (“grock”), **OpenRouter** and ChatGPT said quickly (“chagipity”, “chat gippity”). Measured: hinting the correctly capitalised word fixes these far more often than a typed misspelling, so the hint switch on the Dictionary page matters for words like these.
- 2026-12-01 (ADR-37): **EsyType learns words you fix.** Change a dictated word into a name or term (say “falcon” to “FALCON-9”) and the pill asks “Add “FALCON-9” to your dictionary?”. Not now keeps it under **Suggestions** on the Dictionary page. Everyday rewording is ignored. Switch it off on the Dictionary page.
- 2026-12-01 (ADR-37): **Built-in word lists.** 28 more product names (MacBook, AirPods, Figma, Jira, MongoDB, Node.js…), **Fix common misspellings** in Style ▸ Clean (“definately”, “alot”, “seperate”…), and filler removal now also drops “you know”, “I mean” and “like” when set off by commas. The Dictionary page lists them.
- 2026-11-26: every build gets its own **build number** (the build time, e.g. 0.1.0 (20261126.2144)), shown in the menu bar menu and Settings. `Scripts/install-app.sh` builds, quits the installed EsyType, moves the old app to the Trash and opens the new one.
- 2026-11-26 (EsyMeet 11.5, ADR-35): **Meeting detected.** When Zoom, Teams, FaceTime, Slack, a browser or another call app starts using the microphone, a small prompt offers to transcribe it (Start / Not now). It never starts by itself; switch it off on the EsyMeet page.
- 2026-11-26 (EsyMeet 11.4, ADR-34): **Past meetings.** EsyMeet saves each transcript (text only) as it grows. Past meetings has search, open, rename, delete, Copy, Copy for AI and Export as Text or Markdown to Downloads. Insights shows "Meetings transcribed"; Keep history and Delete All Data cover meetings.
- 2026-11-26 (EsyMeet 11.3, ADR-33): on speakers, "You" lines that only repeat what "Others" just said (the microphone hearing the speakers) are left out, and the EsyMeet page suggests headphones.
- 2026-11-26 (EsyMeet 11.2, ADR-32): the **EsyMeet** page records a meeting: Start, Pause, Stop, a timer, level meters for You and Others, and a live transcript with times and Copy. The menu-bar icon turns red while it records. The transcript isn’t saved yet.
- 2026-11-26 (EsyMeet 11.1, ADR-31): meeting capture under the hood: "You" (microphone) and "Others" (what the Mac plays) as two tracks on one timeline, cut into pieces at pauses, in memory only. Not visible in the app yet. Info.plist asks for "System Audio Recording Only" with its reason.
- 2026-11-25 (ADR-30): **Settings ▸ Connections.** Connect **Google Calendar** read-only (your own Google OAuth client file; PKCE; sign-in kept in the Keychain) to see upcoming events, with Refresh and Disconnect (asks first; deletes local access, then revokes). **AI apps (MCP):** Claude Desktop, Claude Code and Cursor can run `EsyType --mcp`, a local read-only server that lists the events you chose to share — titles and times, details only if you turn them on. Outlook Calendar, Gmail, Slack, Notion and Fireflies are listed as planned. Privacy wording updated: your voice stays on this Mac; the network is also used for a calendar you connect.
- 2026-11-25 (EsyMeet 11.0, ADR-29): engine study for meeting pieces. `transcribe(shortWindow:)` and the `meetingWindow` test measure Whisper's short window; on the M4 meetings will use the normal window. No change for users.
- 2026-11-25 (Windows handover, ADR-27): **Use original** and **Copy** on the typed pill; right Shift for push to talk; **Clean or Verbatim** on Style; use counts for dictionary entries and snippets; a warning when one snippet trigger contains another; Code, Notes and Browser in Insights; typing speed in Settings ▸ General; the engine line opens Models; Privacy settings on History; **Delete All Data**; Privacy and Ready setup steps.
- 2026-11-25 (Windows handover): the **recording pill** is a dark capsule with a light frost in both themes; the voice wave is amber, white and blue; start and stop sounds are off by default; one tap stops hands-free; taps under 0.4 s record nothing; light-theme warning text is darker; custom buttons are at least 32 pt.
- 2026-11-23: **Settings** opens as a panel over the main window (no separate window; a click outside it or Esc closes it), with a sidebar (General, Shortcuts, Recording, Speech, Models, History & Privacy, Permissions, About) and big cards of rows. Page banners have a **switch** instead of ✕: off folds the banner into a small wave pill beside the page title, on opens it again (animated). The **app icon** uses the in-app wave's colours on the banner's night purple.

### Changed
- 2026-12-03 (0.1.3): **EsyType is open source under the MIT licence** (`LICENSE`). New README with a Download for Mac link, install steps, every feature with screenshots (drawn by the app with sample data), shortcuts, models, privacy and building from source.
- 2026-12-03 (0.1.2, ADR-39): **Pill and prompt glass** in Settings ▸ General: a slider from 40% to 100% (solid) for how see-through the recording pill and the meeting prompt are, with a live preview over a light and a dark window. 70% is recommended (today's look); below it a note says text can be harder to read; Use recommended puts it back. Reduce Transparency still makes both solid. The sidebar shows just the release number.
- 2026-12-02: **a release number for every release.** `Scripts/install-app.sh` raises the last number (0.1.0 → 0.1.1) and saves it in `Support/Info.plist` only after a successful install. First one: 0.1.1. The build time stays in brackets, e.g. 0.1.1 (20261202.2346).
- 2026-12-02 (Windows 0.7.3 Settings): the sidebar matches Windows (no icons, the open section in solid purple, "On this Mac" under the version). New **Meetings** section (Detect meetings, your name in meetings, how long meetings are kept, what EsyType reads). **History & Privacy** gains Data and privacy (both folders with their sizes and Open folder), Internet use and its own Delete all EsyType data card. **General** gets an Appearance card with the capsule Follow Mac / Dark / Light switch. **About** follows the Windows layout and adds **Run setup again**. Buttons in Settings are capsule buttons, red outline for deleting.
- 2026-11-26: **Google Calendar is listed as planned** in Settings ▸ Connections, with the AI-app cards hidden, until EsyType ships its own Google client. No more Choose Client File…; developers can still place a client file by hand (README).

### Fixed
- 2026-12-03 (0.1.3): lowering **Pill and prompt glass** now makes the recording pill lighter: its background blur fades too below 70%. Before, only the dark tint on top of the blur changed, so the pill looked the same.
- 2026-12-01: Dictionary ▸ “Show the list” opens again: the arrow did nothing.
- 2026-11-27 (release QA bug 1, ADR-36): dictating into **Chrome** types again instead of "Copied — press ⌘V" when Chrome's accessibility was asleep (a freshly opened Chrome, with no assistive app running). EsyType switches it on when you start recording there and off again when you leave Chrome. Undo Last Dictation (⌃⌘Z) works in Chrome too (2026-12-01).
- 2026-11-26 (QA Connections H1): if the Google sign-in is gone without Disconnect (Keychain item deleted, or access denied), **sharing with AI apps turns off** and the shared events are deleted, at launch and when Connections opens. Before, the switches stayed on but greyed out and AI apps could still read events with details.
- 2026-11-26 (QA Connections M2): AI apps get event times in **this Mac's time zone with its offset** (e.g. `2027-01-16T00:00:00+05:30`), so all-day events keep their date east of UTC.
- 2026-11-26 (EsyMeet): "Others" records only what plays on the current output; it also recorded sound sent to virtual audio devices, such as a virtual microphone.
- 2026-11-25 (QA cleanup bugs 1, 2, 3, 5, 8): **Text Cleanup never drops content.** Only small words people stumble on can be removed as repeats, so names, spelled letters, code words and digits stay; square brackets stay unless they are the engine’s own sound notes; fillers take their commas with them and leave UM, ERM, “um” in quotes and “Uh oh” alone; file names, A.I., 10 : 45, smileys and “...” are left as they are; capitals also after an opening quote, bracket or list dash.
- 2026-11-25 (QA): the typed pill and its Undo no longer vanish early after two dictations; the pill’s shadow isn’t cut off and its text is readable over white windows; it’s centred in full screen with a side Dock; dictating while EsyType is hidden no longer brings its window back; Style ▸ Try it applies Clean; each page opens at its top.
- 2026-11-25 (QA bug 15): a dictation made at a **password field** is copied but no longer saved to History.
- 2026-11-25 (QA bug 8): captions are darker in the light theme (4.7:1 or better on every light surface; they were 3.9–4.2:1). Dark theme unchanged.
- 2026-11-25 (QA bug 10): deleting a History entry asks first and shows which one.
- 2026-11-25 (QA bugs 9, 14, 16, 17): the **microphone test** needs real speech, not one loud moment; every text field has a spoken name for VoiceOver; a **space is added before a word** that follows the cursor; blank Scratchpad notes are never saved.
- 2026-11-25 (QA bugs 7, 11–13): the sidebar's engine line follows a model change at once; counts read "1 word", and the import preview no longer says "dictionary" for snippets; a broken .json file is reported as JSON; **Undo Last Dictation** is off in the menu when there's nothing to undo.
- 2026-11-25 (QA bugs 4–6): the main window can't be dragged below **860 × 600** again; the **microphone list** no longer shows macOS's internal recording device; **Settings is properly modal**: the page behind it is out of reach of VoiceOver and the keyboard, and focus moves into the panel.
- 2026-11-24 (QA bugs 1–3): **Dictation is never reported as typed when nothing takes text**: it's copied and the pill says so. **Quitting while transcribing** no longer aborts; EsyType finishes the dictation first. **Scratchpad** keeps every letter typed or dictated in a new note.
- 2026-11-23: **Lag.** The History page kept the main thread at 100 %. Now 11 %, and 0.4 % with EsyType in the background (ADR-24).
- 2026-11-23: Windows features on the Mac — **Style** per app (Standard, Professional, Formal, Casual, Concise, Custom) with live examples and Try it; Dictionary **words and corrections**, built-in product names, hint switch (off by default), JSON import/export, Delete all; Snippets **whole dictation / anywhere**, {date} {time} {day}, JSON; History **Not inserted**, Edit, CSV/JSON export; Scratchpad **multiple notes**, search, .txt/.md export. Every page has a hero banner with the voice wave.
- 2026-11-23, Insights: animated "Words per day" chart (7 / 30 / 90 days, average line); figures count up, the heatmap fades in, week and category bars grow when the page opens (off with Reduce Motion).
- 2026-11-22, Phase 6: Insights redesigned as in the Windows design — four figure tiles, an 18-week activity heatmap with streak / busiest day / daily average, this week by day, and app kinds; both themes.
- 2026-11-22, Phase 6: new Dictation home ("Welcome back", animated waveform hero, total words / wpm / day streak, recent dictations by day); frosted-glass window and cards; bigger, freely resizable window; EsyType now always shows in the Dock while running.
- 2026-11-22, Phase 6 design: the look now matches the Windows design in light and dark — Georgia italic headings, system text font, purple accent, Windows-style sidebar and cards, glass pill that follows the theme. Appearance defaults to Follow Mac, with Dark and Light in Settings ▸ General.
- 2026-11-22, Phase 6: matches the Windows design — new sidebar (Dictation, EsyMeet "Soon", Insights; Your words: History, Dictionary, Snippets, Style, Scratchpad; Settings), Dictation home with this week's figures and the last dictation, "Typed into ‹app›" pill with Undo for 60 s, Insights (numbers only), Scratchpad, onboarding "About you" and "Appearance", Settings ▸ Models.
- 2026-11-22, Stage 5: **double-tap** the push-to-talk key for hands-free (and again to stop); **Undo Last Dictation** (⌃⌘Z or menu) that removes only the untouched dictated text, never sending ⌘Z; quitting mid-recording releases the microphone.
- 2026-11-22, Stage 4: **Text Cleanup** screen (sidebar ▸ Personalisation): switchable rules for filler words, repeated words, repeated phrases, punctuation and spacing, and sentence capitals, with a live preview. Links, emails, code, numbers and abbreviations are never changed. The filler switch moved here from Settings ▸ Speech.
- 2026-11-22, Stage 3: **Snippets** (sidebar ▸ Snippets): say a trigger phrase to type saved text, multi-line and any script; categories, language, enable/disable, dates, search, CSV import with preview and export. **Grouped sidebar**: Main (Dashboard, Dictation, History), Personalisation (Personal Dictionary, Snippets, Text Cleanup "Soon"), System (AI & Models, Settings). The Dictionary tab moved out of Settings into the sidebar.
- 2026-11-22, Stage 2: **Personal dictionary** (Settings ▸ Dictionary): exact whole-word replacements after Whisper plus spelling hints to Whisper, per-entry language/category/enabled/description, search and filters, conflict warnings, CSV import with preview, CSV export, sample template. Stored only on this Mac (`dictionary.json`, 0600). Also in the main window's sidebar.
- 2026-11-22, Stage 1: start/stop recording sounds (macOS system sounds, toggles, volume); microphone picker with fallback to the system default; "can't hear you" / "no signal" / "mic stopped" warnings while recording; recording limit setting (default **20 min**, was a fixed 30) with warnings at 1 min and a 10 s countdown; Settings ▸ Recording with a 5-second microphone test.
- 2026-11-22: Whisper gets "EsyType" as a vocabulary hint, so the app's name is no longer written "EZ type" (verified on all 4 models, and live through the microphone).
- 2026-11-22, Phase 10 (GitHub beta, not yet published): README, `Scripts/make-dmg.sh`, About ▸ Acknowledgements with bundled licence texts, version shown as "0.1.0 · Beta".
- 2026-11-22, Phase 9: speech model unloads after 10 idle minutes or under memory pressure. Intel Macs decode on the CPU with all physical cores. `Scripts/privacy-check.sh`. Benchmarks for short clips, CPU-only, thread counts, 30-minute audio and unload memory.

### Fixed
- 2026-11-22, Phase 6: ✕ on a finished pill (Copied, error) did nothing; it now dismisses it.
- 2026-11-22, Stage 3: VoiceOver read every badge ("Beta", "Soon") as "Preview, not real data".
- 2026-11-22, Stage 2: the Settings window was titled "Untitled" and, with 8 tabs, hid About behind a chevron; it's now titled by tab and 660 pt wide.
- 2026-11-22, Stage 1: a near-silent recording made Whisper invent text (and take 8 s); recordings without speech are no longer transcribed. The "EsyType" spelling hint made Whisper drop full stops; it's now a punctuated sentence. The log named the default mic "CADefaultDeviceAggregate"; it now names the real device.
- 2026-11-22, real-Mac end-to-end test (`Documentation/REAL_MAC_END_TO_END_TEST_REPORT.md`): **crash when quitting with a model loaded** (whisper.cpp's Metal cleanup at exit; the model is now freed first). Consecutive dictations no longer stick together (a space is added when the text before the cursor doesn't end in one). The log now says why text was copied instead of typed, and gives the AX error when focus can't be read.
- 2026-11-22: EsyType had no Dock icon or menu bar even with its window open, and ⌘C/⌘V/⌘A didn't work in its own text fields (no Edit menu). It now shows in the Dock and has EsyType/Edit/Window menus while a window is open, and goes back to menu-bar-only when the last window closes.
- 2026-11-22: macOS permissions reset after every rebuild (ad-hoc signatures change each build). Local builds are now signed with a self-signed **EsyType Dev** certificate in the developer's login keychain, which `build-app.sh` uses automatically when present, so permissions persist. Allow… for Input Monitoring now also tries a keyboard listener, because the request alone didn't add EsyType to the list on macOS 26. Public DMGs built elsewhere stay ad-hoc until a Developer ID exists.
- 2026-11-22, quality audit (`Documentation/FINAL_QUALITY_AUDIT.md`): **crash when stopping a dictation** (audio tap removed before the engine stopped). Recording now continues across input-device changes (e.g. Bluetooth headphones). Privacy-safe diagnostic logging. Shortcuts re-register only when changed, and conflicts are shown. Accurate microphone wording. `ARCHITECTURE.md`, `PRD.md`, `LICENCES.md` and `TESTING.md` corrected to match the code.
- 2026-11-22: holding Right ⌥ did nothing if Input Monitoring was allowed while another app was in front; the listener now retries every 2 s (in source; ships with the next install).
- 2026-11-22: dictation silently did nothing when permissions were missing (they reset whenever the app's signature changes). Home now lists missing permissions with Allow buttons, and the first dictation asks for the microphone. `build-app.sh` accepts a self-signed identity (`ESYTYPE_SIGN_IDENTITY`) so permissions survive rebuilds.
- 2026-11-22: opening EsyType (Spotlight, Finder) showed nothing when it was already running or after onboarding, since it's a menu-bar app and the icon can sit behind the notch. It now opens the main window; at login it still starts quietly. A second copy hands over to the running one instead of competing for the shortcuts.
- 2026-11-22: warning and success text were unreadable in light mode (1.4:1 and 2.1:1 contrast); now ≥ 5:1.
- 2026-11-22, Phase 7: dictation history (search, copy, delete, clear all, retention, optional source app), saved before pasting so nothing is lost. Working Settings: open at login, push-to-talk key and hands-free shortcut choices, model, language, translate to English, English filler removal, history options. Text cleanup removes Whisper markers.
- 2026-11-22, Phase 6: dictation now types into the app you're in (clipboard borrowed for ⌘V, then put back exactly). Falls back to copying when Accessibility is off, you switched apps, nothing has focus, or the field is a password field. Paste Last Transcript (menu, ⌃⌘V), kept in memory only. Layout-aware ⌘V.
- 2026-11-22, Phase 5: dictation works end to end, ending on the clipboard. Hold Right ⌥ (needs Input Monitoring) or press ⌃⌥Space for hands-free, Esc cancels. New `AudioRecorder` (16 kHz, in memory only), `DictationMachine` (tested shortcut rules), `Hotkeys`, `DictationController`; the overlay shows live levels. whisper.framework is now embedded in the app.

### Fixed
- 2026-11-22: audio conversion lost 7–15 % of samples when the microphone delivered buffers over 4,096 frames (found by the new converter test before release).
- 2026-11-22, Phase 4 (English): whisper.cpp b5454 linked through a pinned SwiftPM binary target. New `WhisperEngine` module with the `WhisperCppEngine` actor (load a model, transcribe 16 kHz audio, detect the language; all whisper.cpp output silenced). First real model downloads and a real-network resume. Benchmarks for all 4 models on the M4. Hindi/Marathi testing waits for clips.
- 2026-11-22, Phase 3: real model downloads. `ModelStore` downloads from the pinned Hugging Face revision with progress, cancel, resume (HTTP Range), retries, a duplicate guard and a disk check, then verifies exact size and SHA-256 before an atomic install into `~/Library/Application Support/EsyType/Models/`. New Models page (download, cancel, remove with confirmation). The onboarding download step is now real. 11 new tests (22 in total).
- 2026-11-22, Phase 2: `HardwareDetector`, `DiskSpace` and `Recommender` in EsyTypeCore with 8 new tests (11 in total). Onboarding now shows this Mac's real hardware and the recommended model with its reason, warnings and any disk shortfall. The download is still simulated (Phase 3).
- 2026-11-22, Phase 1: first runnable preview build (0.1.0). Universal app bundle via `Scripts/build-app.sh`. EsyAI design system with bundled Barlow and Instrument Serif fonts, and Liquid Glass with fallbacks. Menu-bar menu, 7-step onboarding with live permission status, main window and Settings shells, a recording overlay with 6 states and simulated levels, a provisional app icon, and `LevelMeter` with unit tests. Model, dictation and history features are shown as labelled previews.
- 2026-11-22: competitor research for hotkey and insertion approaches (internal notes, not published). ADR-5 and ADR-6 updated.
- 2026-11-22: Phase 0 research and planning documents (PRD, architecture, model registry, licences, testing strategy, research reports, UI design proposal). No application code yet.
