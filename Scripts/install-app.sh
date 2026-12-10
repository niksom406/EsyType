#!/bin/zsh
# Builds EsyType as the next release (0.1.0 → 0.1.1, or the version given: install-app.sh 0.2.0) and installs it in /Applications: quits the installed copy (it
# finishes any dictation first), moves the old app to the Trash (recoverable, never deleted) and opens the new one.
# The release number is saved in Support/Info.plist only after a successful install, so a failed run doesn't use one up.
set -euo pipefail
cd "${0:A:h}/.."
DEST=/Applications/EsyType.app
EXE="$DEST/Contents/MacOS/EsyType"

# AI apps may run "EsyType --mcp" servers; those aren't the app and keep working from the old copy until restarted.
running() { pgrep -fl "$EXE" | grep -v -- "--mcp" | grep -q .; }

VERSION=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" Support/Info.plist)
[[ "$VERSION" =~ '^[0-9]+\.[0-9]+\.[0-9]+$' ]] || { echo "Support/Info.plist version \"$VERSION\" isn't x.y.z" >&2; exit 1; }
PARTS=(${(s:.:)VERSION})
NEXT=${1:-"$PARTS[1].$PARTS[2].$((PARTS[3] + 1))"}
[[ "$NEXT" =~ '^[0-9]+\.[0-9]+\.[0-9]+$' ]] || { echo "Version \"$NEXT\" isn't x.y.z" >&2; exit 1; }

ESYTYPE_VERSION=$NEXT Scripts/build-app.sh release

if running; then
  osascript -e "tell application \"$DEST\" to quit"
  for _ in {1..60}; do running || break; sleep 0.5; done
  running && { echo "EsyType in Applications didn't quit; quit it and run this again." >&2; exit 1; }
fi

if [[ -d "$DEST" ]]; then
  OLD=$(/usr/libexec/PlistBuddy -c "Print CFBundleVersion" "$DEST/Contents/Info.plist" 2>/dev/null || echo old)
  mv "$DEST" ~/.Trash/"EsyType $OLD $(date +%H%M%S).app"
fi
ditto build/EsyType.app "$DEST"
codesign --verify --strict "$DEST"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $NEXT" Support/Info.plist
echo "Installed $(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" "$DEST/Contents/Info.plist") ($(/usr/libexec/PlistBuddy -c "Print CFBundleVersion" "$DEST/Contents/Info.plist")) in /Applications"

# Only one EsyType runs at a time: a copy started from elsewhere (a build or test folder) would take over.
ALL=$(pgrep -fl "EsyType.app/Contents/MacOS/EsyType" || true) # captured first, so the greps below don't list themselves
if OTHER=$(print -r -- "$ALL" | grep -vF " $EXE" | grep -v -- "--mcp" | grep .); then
  echo "Another EsyType is running, so opening the installed one would just show that copy:" >&2
  echo "$OTHER" >&2
  echo "Quit it, then open EsyType from Applications." >&2
else
  open "$DEST"
fi
