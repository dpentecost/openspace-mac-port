#!/bin/bash
# Signs with the Developer ID, notarises and staples one build on the Air (P6 step 9;
# P6-AIR-NOTARISE.md, Part B). Written and tested (up to notarytool) on the Mini.
#
# usage: sign-and-notarise.sh --in <to-air/<build-id>> --out <from-air/<build-id>>
#            --work <scratch folder on the Air's own disk>
#            --identity "<Developer ID Application: ...>" --profile <notarytool keychain profile>
#            [--dry-run]
#
# It never holds the identity, Team ID or profile name (all arguments), never reads or asks
# for a password, never calls `notarytool store-credentials`, writes only to --out and
# --work, and sends nothing anywhere but Apple's notary service (through notarytool).
# --dry-run (for testing on the Mini with --identity -): every step, but the notarytool and
# stapler commands are printed instead of run, and spctl's answer is not judged.
# On any failure: a one-line reason, the logs written so far stay in --out, exit non-zero.
set -uo pipefail
IN=""; OUT=""; WK=""; ID=""; PROFILE=""; DRY=0
while [ $# -gt 0 ]; do
  case "$1" in
    --in) IN=$2; shift 2 ;; --out) OUT=$2; shift 2 ;; --work) WK=$2; shift 2 ;;
    --identity) ID=$2; shift 2 ;; --profile) PROFILE=$2; shift 2 ;;
    --dry-run) DRY=1; shift ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
done
[ -n "$IN" ] && [ -n "$OUT" ] && [ -n "$WK" ] && [ -n "$ID" ] && [ -n "$PROFILE" ] || {
  echo "usage: --in <dir> --out <dir> --work <dir> --identity <name> --profile <name> [--dry-run]" >&2; exit 2; }
[ "$ID" = - ] && [ $DRY = 0 ] && { echo "STOP: an ad hoc identity cannot be notarised (use --dry-run)" >&2; exit 2; }
IN=$(cd "$IN" && pwd) || exit 2
mkdir -p "$OUT" "$WK"; OUT=$(cd "$OUT" && pwd); WK=$(cd "$WK" && pwd)
case "$OUT" in "$IN"*) echo "STOP: --out must not be inside --in" >&2; exit 2 ;; esac
LOG="$OUT/sign-and-notarise.log"
say() { echo "$(date '+%F %T') $*" | tee -a "$LOG"; }
fail() { say "FAILED: $*"; finish 1; }
nt() {  # notarytool / stapler: run, or print in a dry run
  if [ $DRY = 1 ]; then say "dry-run: xcrun $*"; return 0; fi
  xcrun "$@"
}
# The submission's id and status from notarytool's JSON (stdout only: stderr goes to its own
# file, so a progress line or warning there cannot spoil the JSON; P6a review A1). If the JSON
# still does not parse: the last "id" and "status" in it; if only the id is known: notarytool
# info <id>. Prints "<id> <status>".
sub_status() {  # sub_status <json file>
  local j=$1 r
  r=$(/usr/bin/python3 -I - "$j" <<'PY' 2>/dev/null
import json, re, sys
t = open(sys.argv[1], errors="replace").read()
try:
    d = json.loads(t)
    print(d.get("id", ""), d.get("status", ""))
except Exception:
    ids = re.findall(r'"id"\s*:\s*"([0-9a-fA-F-]{8,})"', t) or \
        re.findall(r'\bid:\s*([0-9a-fA-F]{8}-[0-9a-fA-F-]{27,})', t)
    st = re.findall(r'"status"\s*:\s*"([A-Za-z ]+)"', t) or re.findall(r'\bstatus:\s*([A-Za-z ]+?)\s*$', t, re.M)
    print(ids[-1] if ids else "", st[-1] if st else "")
PY
)
  local id=${r%% *} st=${r#* }
  if [ -n "$id" ] && [ -z "$st" ] && [ $DRY = 0 ]; then
    xcrun notarytool info "$id" --keychain-profile "$PROFILE" --output-format json > "$j.info" 2> "$j.info.stderr"
    st=$(/usr/bin/python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1])).get("status",""))' "$j.info" 2>/dev/null)
  fi
  echo "$id $st"
}
finish() {
  # The result line first, then the hashes, so the log does not grow after it is hashed
  # (trip 1: sign-and-notarise.log and script-output.txt failed their own check).
  # script-output.txt is the caller's `tee` of this script's output: it is still being
  # written when this runs, so it is left out of SHA256SUMS.
  say "result: $([ "$1" = 0 ] && echo OK || echo FAILED); writing SHA256SUMS (all files but script-output.txt)"
  ( cd "$OUT" && find . -type f ! -name SHA256SUMS ! -name .DS_Store ! -name script-output.txt -print0 |
    sort -z | xargs -0 shasum -a 256 > SHA256SUMS )
  exit "$1"
}
say "sign-and-notarise: in=$IN out=$OUT dry_run=$DRY"

# 1. checksums, and no key file
( cd "$IN" && shasum -a 256 -c SHA256SUMS ) > "$OUT/checksums-in.txt" 2>&1 || fail "a checksum in --in does not match (checksums-in.txt)"
keys=$(find "$IN" \( -name '*.p12' -o -name '*.p8' -o -name '*.pem' -o -name '*.key' \) -print)
[ -z "$keys" ] || fail "a key file is in --in: $(echo "$keys" | head -1)"
if [ -x "$IN/packaging/check-no-secrets.sh" ]; then
  "$IN/packaging/check-no-secrets.sh" "$IN" > "$OUT/check-no-secrets-in.txt" 2>&1 || fail "check-no-secrets found something in --in (check-no-secrets-in.txt)"
fi
# the notary profile answers (notarytool's own words on failure; the Domebase lesson)
if [ $DRY = 0 ]; then
  xcrun notarytool history --keychain-profile "$PROFILE" > "$OUT/notary-history-check.txt" 2>&1 ||
    fail "notarytool history failed: $(head -1 "$OUT/notary-history-check.txt")"
fi

# 2. unzip
rm -rf "$WK/apps"; mkdir -p "$WK/apps"
ditto -x -k "$IN/OpenSpace-unsigned.zip" "$WK/apps" || fail "unzip"
A="$WK/apps/OpenSpace-apps"; [ -d "$A/OpenSpace.app" ] || fail "no OpenSpace-apps/OpenSpace.app in the zip"

# 3. sign with the Developer ID: the same sign.sh the Mini tested. The Developer ID uses
# map-no-dlv.txt (no disable-library-validation: one Team ID; proved on the Air, P7 step 10,
# reports/p7/air-dlv.md); an ad hoc dry run keeps map.txt (ad hoc code has no Team ID).
if [ "$ID" = - ]; then
  ENT_MAP=${ENT_MAP:-map.txt} bash "$IN/packaging/sign.sh" "$A" - >> "$LOG" 2>&1 || fail "sign.sh"
else
  ENT_MAP=${ENT_MAP:-map-no-dlv.txt} bash "$IN/packaging/sign.sh" "$A" "$ID" --timestamp >> "$LOG" 2>&1 || fail "sign.sh"
fi

# 4. verify each app
for a in "$A"/*.app; do
  codesign --verify --deep --strict -vv "$a" >> "$OUT/verify.txt" 2>&1 || fail "codesign verify: $(basename "$a")"
done

# 5. zip the three apps
ditto -c -k --keepParent "$A" "$WK/OpenSpace-apps.zip" || fail "zip"

# 6-7. submit, wait, and keep the log whatever the result
nt notarytool submit "$WK/OpenSpace-apps.zip" --keychain-profile "$PROFILE" --wait --output-format json > "$OUT/notary-apps.json" 2> "$OUT/notary-apps.stderr"
SUB=$(sub_status "$OUT/notary-apps.json")
[ $DRY = 1 ] && SUB="dry-run Accepted"
SID=${SUB%% *}; STATUS=${SUB#* }
[ -n "$SID" ] && nt notarytool log "$SID" --keychain-profile "$PROFILE" > "$OUT/notary-apps-log.json" 2> "$OUT/notary-apps-log.stderr"
say "apps: submission ${SID:-?} status ${STATUS:-?}"
[ "$STATUS" = Accepted ] || fail "the apps were not accepted ($STATUS; notary-apps-log.json)"

# 8. staple the apps; the DMG: the three apps, README.md and LICENSES.md; sign, submit, staple
for a in "$A"/*.app; do nt stapler staple "$a" >> "$LOG" 2>&1 || fail "staple $(basename "$a")"; done
D="$WK/dmg"; rm -rf "$D"; mkdir -p "$D"
ditto "$A" "$D"
cp "$IN/README.md" "$IN/LICENSES.md" "$D/" 2>/dev/null
ln -s /Applications "$D/Applications"
BID=$(basename "$IN")
DMG="$WK/OpenSpace-$BID.dmg"; rm -f "$DMG"
hdiutil create -quiet -volname "OpenSpace" -srcfolder "$D" -ov -format UDZO "$DMG" || fail "hdiutil create"
if [ "$ID" = - ]; then codesign --force --sign - "$DMG" || fail "sign the DMG"
else codesign --force --sign "$ID" --timestamp "$DMG" || fail "sign the DMG"; fi
nt notarytool submit "$DMG" --keychain-profile "$PROFILE" --wait --output-format json > "$OUT/notary-dmg.json" 2> "$OUT/notary-dmg.stderr"
SUB=$(sub_status "$OUT/notary-dmg.json")
[ $DRY = 1 ] && SUB="dry-run Accepted"
SID=${SUB%% *}; STATUS=${SUB#* }
[ -n "$SID" ] && nt notarytool log "$SID" --keychain-profile "$PROFILE" > "$OUT/notary-dmg-log.json" 2> "$OUT/notary-dmg-log.stderr"
say "dmg: submission ${SID:-?} status ${STATUS:-?}"
[ "$STATUS" = Accepted ] || fail "the DMG was not accepted ($STATUS; notary-dmg-log.json)"
nt stapler staple "$DMG" >> "$LOG" 2>&1 || fail "staple the DMG"

# 9. Gatekeeper and the stapled tickets
{ for a in "$A"/*.app; do spctl --assess -vv --type execute "$a" 2>&1; done
  spctl --assess -vv --type open --context context:primary-signature "$DMG" 2>&1
} > "$OUT/spctl.txt"
{ for a in "$A"/*.app; do nt stapler validate "$a" 2>&1; done; nt stapler validate "$DMG" 2>&1; } > "$OUT/stapler-validate.txt"
if [ $DRY = 0 ]; then
  grep -q 'rejected' "$OUT/spctl.txt" && fail "spctl rejected something (spctl.txt)"
fi

# 10. write the results
ditto -c -k --keepParent "$A" "$OUT/OpenSpace-apps-stapled.zip" || fail "zip the stapled apps"
cp "$DMG" "$OUT/" || fail "copy the DMG"
say "done: $(basename "$DMG") and the stapled apps in $OUT"
finish 0
