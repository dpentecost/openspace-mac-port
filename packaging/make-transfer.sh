#!/bin/bash
# Writes one build's transfer folder for the Air (P6 step 9): <dest>/<build-id>/ with
#   OpenSpace-unsigned.zip  the three apps (ad hoc signed; the Air re-signs over it), in a
#                           folder OpenSpace-apps, made with ditto -c -k --keepParent
#   packaging/              sign.sh, sign-and-notarise.sh, entitlements/, check-no-secrets.sh
#   README.md, LICENSES.md  for the DMG
#   BUILD.txt               the commit, the build tree, check-bundle's summary, the P6a results
#   SHA256SUMS
# usage: packaging/make-transfer.sh <folder with the three signed apps> <dest> [<build-id>]
#   EXTRA_FILES, EXTRA_DOC: more files into the folder (P7 step 10: the test video, P7-AIR-DLV.md)
#   build-id default p6-<yyyymmdd>-<short commit>-<n>, n the next free number.
# Refuses if check-no-secrets.sh finds anything, before and after writing.
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
SRCD=$(cd "${1:?usage: make-transfer.sh <apps folder> <dest> [build-id]}" && pwd)
DEST=${2:?dest}; mkdir -p "$DEST"; DEST=$(cd "$DEST" && pwd)
COMMIT=$(git -C "$REPO" rev-parse --short HEAD)
if [ -n "${3:-}" ]; then BID=$3; else
  n=1; while [ -e "$DEST/p6-$(date +%Y%m%d)-$COMMIT-$n" ]; do n=$((n + 1)); done
  BID="p6-$(date +%Y%m%d)-$COMMIT-$n"
fi
T="$DEST/$BID"; [ -e "$T" ] && { echo "exists: $T" >&2; exit 1; }
"$REPO/packaging/check-no-secrets.sh" "$REPO/packaging" "$SRCD"
[ -z "$(git -C "$REPO" status --porcelain -- packaging)" ] || { echo "packaging/ has uncommitted changes: commit first" >&2; exit 1; }
STAGE=$(mktemp -d)/OpenSpace-apps; mkdir -p "$STAGE"
for a in "OpenSpace.app" "OpenSpace Desktop.app" "OpenSpace Dome.app"; do ditto "$SRCD/$a" "$STAGE/$a"; done
mkdir -p "$T/packaging"
ditto -c -k --keepParent "$STAGE" "$T/OpenSpace-unsigned.zip"
cp "$REPO/packaging/sign.sh" "$REPO/packaging/sign-and-notarise.sh" "$REPO/packaging/check-no-secrets.sh" "$T/packaging/"
ditto "$REPO/packaging/entitlements" "$T/packaging/entitlements"
cp "$SRCD/OpenSpace.app/Contents/Resources/README.md" "$SRCD/OpenSpace.app/Contents/Resources/LICENSES.md" "$T/"
# EXTRA_FILES (P7 step 10): "<file>:<name in the folder>" pairs, space-separated, e.g. the
# test video for P7-AIR-DLV.md (EXTRA_FILES="work/video/p4-tour-hevc-20M-2048.mp4:test-video.mp4")
for e in ${EXTRA_FILES:-}; do cp "${e%%:*}" "$T/${e##*:}"; done
[ -n "${EXTRA_DOC:-}" ] && cp "$EXTRA_DOC" "$T/"
{ echo "build $BID"
  echo "repository $COMMIT ($(git -C "$REPO" log -1 --format=%cd --date=iso))"
  echo "OpenSpace tree $(plutil -extract OSMacOpenSpaceTree raw "$SRCD/OpenSpace.app/Contents/Info.plist" 2>/dev/null)"
  echo "bundle $(plutil -extract CFBundleIdentifier raw "$SRCD/OpenSpace.app/Contents/Info.plist") $(plutil -extract CFBundleVersion raw "$SRCD/OpenSpace.app/Contents/Info.plist")"
  "$REPO/packaging/check-bundle.sh" "$SRCD/OpenSpace.app" "transfer-$BID" | head -1
  echo
  echo "P6a results: ${P6A_RESULTS:-see reports/REPORT-P6a.md}"
  echo
  echo "On the Air: P6-AIR-NOTARISE.md, Part B. The script is packaging/sign-and-notarise.sh."
} > "$T/BUILD.txt"
( cd "$T" && find . -type f ! -name SHA256SUMS ! -name .DS_Store -print0 | sort -z | xargs -0 shasum -a 256 > SHA256SUMS )
"$REPO/packaging/check-no-secrets.sh" "$T"
echo "transfer folder: $T ($(du -sh "$T" | cut -f1))"
