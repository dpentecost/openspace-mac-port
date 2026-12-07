#!/bin/bash
# P5b Study 4: Qt 6 (qtbase: Core, Gui, Widgets, Network) from the pinned vcpkg, in the folder,
# as dynamic frameworks, into work/build/qt (manifest deps/qt/vcpkg.json). Reports the time,
# the licence vcpkg records, the build trees' size (deleted after with --clean) and the size
# kept. Never run while a measured block runs (when-idle.sh refuses to start during a build).
# usage: scripts/p5b/build-qt.sh [--clean]
set -eu
REPO="$(cd "$(dirname "$0")/../.." && pwd)"; WORK="$REPO/work"; BREW=/opt/homebrew
export PATH="$BREW/bin:$PATH"
. "$REPO/pins.env"
export MACOSX_DEPLOYMENT_TARGET=$MACOS_FLOOR
export VCPKG_ROOT="$WORK/src/vcpkg" VCPKG_DISABLE_METRICS=1
export VCPKG_DEFAULT_BINARY_CACHE="$WORK/build/vcpkg-bincache"
export X_VCPKG_ASSET_SOURCES="x-azurl,file://$WORK/build/vcpkg-assets,,readwrite"
# MIRROR=1 (as build-all.sh, P7 step 3): Qt's sources from the mirror's asset cache, never the network
[ "${MIRROR:-0}" = 1 ] && export X_VCPKG_ASSET_SOURCES="x-azurl,file://$MIRROR_DIR/vcpkg-assets,,read;x-block-origin"
mkdir -p "$VCPKG_DEFAULT_BINARY_CACHE"  # a fresh tree (clean-build.sh) has none yet
OUT="$WORK/build/qt"; LOG="$WORK/logs/p5b-qt"; mkdir -p "$LOG"
t0=$(date +%s)
"$VCPKG_ROOT/vcpkg" install --triplet=arm64-osx-dynamic --host-triplet=arm64-osx \
    --x-manifest-root="$REPO/deps/qt" --x-install-root="$OUT" \
    --x-buildtrees-root="$WORK/build/qt-buildtrees" > "$LOG/install.log" 2>&1
t1=$(date +%s)
echo "qt build: $(( (t1 - t0) / 60 )) min" | tee "$LOG/summary.txt"
C="$OUT/arm64-osx-dynamic/share/qtbase/copyright"
{ echo "--- licence (vcpkg share/qtbase/copyright, first lines and SPDX ids)"; head -5 "$C"
  grep -oE 'SPDX-License-Identifier: [^ ]+|LicenseRef-[A-Za-z0-9.-]+|(L?GPL|GFDL)-[0-9.]+(-only|-or-later)?( WITH [A-Za-z0-9.-]+)?' "$C" | sort | uniq -c | sort -rn | head -20
  echo "--- installed features"; "$VCPKG_ROOT/vcpkg" list --x-install-root="$OUT" 2>/dev/null | grep -i qt
} >> "$LOG/summary.txt"
echo "build trees: $(du -sh "$WORK/build/qt-buildtrees" | cut -f1); kept: $(du -sh "$OUT" | cut -f1)" | tee -a "$LOG/summary.txt"
if [ "${1:-}" = "--clean" ]; then rm -rf "$WORK/build/qt-buildtrees"; echo "build trees deleted" | tee -a "$LOG/summary.txt"; fi
