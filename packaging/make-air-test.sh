#!/bin/bash
# Writes an ad hoc build for testing on the Air BEFORE it goes to the notary (P6b ruling: the
# new loop). <dest>/<build-id>/: OpenSpace-adhoc.zip (the three apps, ditto), startcount.sh,
# AIR-TEST.md (what to run), view.lua (step 6's still view), SHA256SUMS. No signing, no keychain, no credentials on the Air.
# usage: packaging/make-air-test.sh <folder with the three ad hoc signed apps> <dest> [<build-id>]
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
SRCD=$(cd "${1:?usage}" && pwd); DEST=${2:?dest}; mkdir -p "$DEST"; DEST=$(cd "$DEST" && pwd)
COMMIT=$(git -C "$REPO" rev-parse --short HEAD)
BID=${3:-airtest-$(date +%Y%m%d)-$COMMIT}
T="$DEST/$BID"; [ -e "$T" ] && { echo "exists: $T" >&2; exit 1; }
"$REPO/packaging/check-no-secrets.sh" "$SRCD"
STAGE=$(mktemp -d)/OpenSpace-apps; mkdir -p "$STAGE"
for a in "OpenSpace.app" "OpenSpace Desktop.app" "OpenSpace Dome.app"; do ditto "$SRCD/$a" "$STAGE/$a"; done
mkdir -p "$T"
ditto -c -k --keepParent "$STAGE" "$T/OpenSpace-adhoc.zip"
cp "$REPO/packaging/startcount.sh" "$T/"
# view.lua: the still view for step 6, run with dofile from the console (P7a review, ruling 3)
"$REPO/work/py-venv/bin/python" "$REPO/tools/p7/air-view.py" > "$T/view.lua"
VER=$(plutil -extract CFBundleVersion raw "$SRCD/OpenSpace.app/Contents/Info.plist")
# The sheet names the SSD as /Volumes/<SSD>/ (so the repository and its public copy carry no
# volume name); the copy for the tester gets the real one, from <dest>
case "$DEST" in /Volumes/*/*) VOL=${DEST#/Volumes/}; VOL=${VOL%%/*} ;; *) VOL='<SSD>' ;; esac
sed -e "s|@BID@|$BID|g" -e "s|@VER@|$VER|g" -e "s|@COMMIT@|$COMMIT|g" -e "s|/Volumes/<SSD>/|/Volumes/$VOL/|g" \
  "$REPO/packaging/AIR-TEST.md" > "$T/AIR-TEST.md"
( cd "$T" && find . -type f ! -name SHA256SUMS ! -name .DS_Store -print0 | sort -z | xargs -0 shasum -a 256 > SHA256SUMS )
"$REPO/packaging/check-no-secrets.sh" "$T"
echo "air test folder: $T ($(du -sh "$T" | cut -f1))"
