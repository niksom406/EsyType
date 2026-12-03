# GitHub release install test, 2026-12-03

**Release tested:** [EsyType 0.1.3 (beta)](https://github.com/niksom406/EsyType/releases/tag/v0.1.3), marked Latest,
published 2026-12-03 00:38 UTC. Asset `EsyType-0.1.3.dmg`, 10,916,408 bytes, plus `EsyType-0.1.3.dmg.sha256`.

**Overall: BLOCKED.** Only the release file checks were run. The clean-install walkthrough (steps 5–7: first run,
permissions, model download, first dictation, reinstall) needs a clean macOS account or a separate Mac. This Mac has a
single user account, which already has EsyType installed, its data, a downloaded model and granted permissions.
Running the test there would not show what a new user sees. No local build was used as a substitute.

## 1–3. Release file checks (Real device, downloaded from GitHub)

| Check | Result | Evidence |
|---|---|---|
| Version on GitHub | PASS | Release “EsyType 0.1.3 (beta)”, tag `v0.1.3`, Latest, not draft or pre-release |
| File name and size | PASS | `EsyType-0.1.3.dmg`, 10,916,408 bytes (10.9 MB) |
| SHA-256 matches the release | PASS | `fd7b8db9…eb4d4eb5`, same as the release notes and the `.sha256` asset |
| `.sha256` file usable with `shasum -c` | **FAIL (minor)** | The file lists `build/EsyType-0.1.3.dmg`, so `shasum -a 256 -c` says “1 listed file could not be read”. Fixed in `Scripts/make-dmg.sh` for the next release. The README’s compare-by-eye step is unaffected |
| DMG integrity | PASS | `hdiutil verify`: checksum VALID; mounts read-only |
| DMG layout | PASS | `EsyType.app` and an `Applications` shortcut, so drag-to-install works |
| App version inside | PASS | 0.1.3 (20261203.0038), bundle ID `co.uk.esyai.esytype`, minimum macOS 14.0 (matches README) |
| Universal | PASS | `lipo -archs`: `x86_64 arm64` (README and release claim universal) |
| Code signature | Signed, not notarised | Signed by a self-signed certificate “EsyType Dev”, no Team ID, hardened runtime. `codesign --verify --deep --strict`: OK. The DMG itself isn’t signed |
| Gatekeeper | Rejected, as documented | `spctl -a -t exec`: **rejected**. So a downloaded copy is blocked on first open and needs **Open Anyway**, as the README and release notes say |

## 4. “Open Anyway” instructions

The README and release notes agree, and they match Gatekeeper rejecting the app. **Unverified:** the actual dialog
wording, whether the Open Anyway button appears for a copy downloaded in a browser (quarantined), and whether macOS 26
asks for an admin password at that step. Seeing that needs a quarantined download opened in a clean account.

## 5–7. First run, first dictation, reinstall: BLOCKED

Not run: Welcome screen, microphone deny/allow and recovery text, Accessibility explanation, Input Monitoring being
optional, model recommendation/download/cancel/verify, name and appearance steps, dictation into TextEdit, the copy
fallback, pill/Settings/History/EsyMeet, relaunch from /Applications, reinstall and whether permissions survive.

To unblock: create a standard macOS user (System Settings ▸ Users & Groups), log in to it, download the DMG in Safari
there, and allow one model download (Whisper Base Q8_0, 81.8 MB, is the smallest).

## 8. Could a non-technical user install it?

Can’t be answered without the walkthrough. From the file checks: the download is genuine, universal and installs by
drag-and-drop. The one expected obstacle is the Gatekeeper block, which the README covers step by step.
