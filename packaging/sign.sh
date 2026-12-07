#!/bin/bash
# Signs the three apps inside out, with the hardened runtime and the entitlements in
# packaging/entitlements/ (map.txt) (P6 step 8.2). ONE script for both machines:
#   the Mini:  packaging/sign.sh <folder with the apps> -
#   the Air:   sign.sh <folder with the apps> "<Developer ID Application: ...>" --timestamp
# (sign-and-notarise.sh calls it so), so the Air runs exactly what the Mini tested.
# It holds no identity, Team ID or password, and reads no keychain item itself.
# ENT_MAP: the entitlement map in packaging/entitlements/ (default map.txt). P7 step 10:
# ENT_MAP=map-no-dlv.txt signs without disable-library-validation (the Air's Developer ID test).
#
# Order: loose libraries; node; each framework's Versions/A (CEF's own libraries first);
# the Qt plugins; the five CEF helpers; OpenSpace and OpenSpaceLauncher; the app; the two
# start apps. No --deep for signing (Apple advises against it); --deep only to verify.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
DIR=$(cd "${1:?usage: sign.sh <folder with the apps> <identity> [--timestamp]}" && pwd)
ID=${2:?identity: - for ad hoc, or the Developer ID name}
TS=()
[ "${3:-}" = --timestamp ] && TS=(--timestamp)
ENT="$HERE/entitlements"; MAP="$ENT/${ENT_MAP:-map.txt}"
[ -f "$MAP" ] || { echo "no entitlement map $MAP" >&2; exit 1; }
echo "entitlement map: $(basename "$MAP")"
APP="$DIR/OpenSpace.app"; C="$APP/Contents"
[ -d "$APP" ] || { echo "no OpenSpace.app in $DIR" >&2; exit 1; }
[ "$ID" = - ] && [ -n "${TS[*]+x}" ] && { echo "--timestamp needs a real identity" >&2; exit 1; }

ent_for() {  # ent_for <path relative to DIR>: the entitlements file, or nothing
  awk -F'\t' -v p="$1" '!/^#/ && NF == 2 && $1 == p {print $2; exit}' "$MAP"
}
n=0
sign() {  # sign <path>
  local p=$1 rel e args
  rel=${p#"$DIR"/}
  e=$(ent_for "$rel")
  args=(--force --options runtime --sign "$ID" ${TS[@]+"${TS[@]}"})
  [ -n "$e" ] && args+=(--entitlements "$ENT/$e")
  codesign "${args[@]}" "$p"
  n=$((n + 1))
  echo "signed ${rel}${e:+  [$e]}"
}

# 1. loose libraries (Mesa, the Vulkan loader, libmpv, Qt's libraries); no .node add-ons ship
for f in "$C"/Frameworks/*.dylib; do sign "$f"; done
find "$C" -name '*.node' -type f -print0 | while IFS= read -r -d '' f; do sign "$f"; done
# 2. node
sign "$C/MacOS/node"
# 3. frameworks: CEF's own libraries first, then each framework's Versions/A
for f in "$C/Frameworks/Chromium Embedded Framework.framework/Libraries"/*.dylib; do sign "$f"; done
for fw in "$C"/Frameworks/*.framework; do
  if [ -d "$fw/Versions/A" ]; then sign "$fw/Versions/A"; else sign "$fw"; fi  # CEF's is flat
done
# 4. the Qt plugins
if [ -d "$C/PlugIns" ]; then
  find "$C/PlugIns" -name '*.dylib' -type f -print0 | sort -z | while IFS= read -r -d '' f; do sign "$f"; done
fi
# 5. the five CEF helpers
for h in "$C"/Frameworks/OpenSpace\ Helper*.app; do sign "$h"; done
# 6. the show binary and the launcher
sign "$C/MacOS/OpenSpace"
[ -f "$C/MacOS/OpenSpaceLauncher" ] && sign "$C/MacOS/OpenSpaceLauncher"
# 7. the app
sign "$APP"
# 8. the start apps
for s in "$DIR/OpenSpace Desktop.app" "$DIR/OpenSpace Dome.app"; do [ -d "$s" ] && sign "$s"; done

# checks: each app verifies deeply and strictly
for a in "$APP" "$DIR/OpenSpace Desktop.app" "$DIR/OpenSpace Dome.app"; do
  [ -d "$a" ] || continue
  codesign --verify --deep --strict -vv "$a" 2>&1 | sed "s|^|verify: |"
done
echo "sign.sh: done (identity ${ID:0:1}$([ "$ID" = - ] && echo ' (ad hoc)' || echo '…'))"
