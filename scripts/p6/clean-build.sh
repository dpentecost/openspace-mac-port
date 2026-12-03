#!/bin/bash
# P6b step 12: the app from a clean clone of this repository, in a new folder, with the
# product settings. Logs each stage's time to <clean>/clean-build-times.txt.
# usage: scripts/p6/clean-build.sh <new folder> [commit, default HEAD]
#   RESUME=1: reuse the folder and skip the stages its times file lists as done
# Data: SEED_SYNC clones this repo's data/sync (APFS copy-on-write) into the clean tree's own
# OSMAC_DATA; the sync folder is not part of the bundle. Never run during a measured block.
set -eu
REPO="$(cd "$(dirname "$0")/../.." && pwd)"
C="$1"; REF="${2:-HEAD}"
if [ "${RESUME:-0}" = 1 ]; then :; else [ -e "$C" ] && { echo "$C exists"; exit 1; }
git clone -q "$REPO" "$C"; git -C "$C" -c advice.detachedHead=false checkout -q "$(git -C "$REPO" rev-parse "$REF")"; fi
T="$C/clean-build-times.txt"; mkdir -p "$C/work/logs"
step() { local name=$1; shift; [ "${RESUME:-0}" = 1 ] && grep -q "done $name " "$T" 2>/dev/null && return 0; local t0=$(date +%s); echo "$(date '+%F %T') start $name" | tee -a "$T"
  "$@" > "$C/work/logs/clean-$name.log" 2>&1 || { rc=$?; echo "$(date '+%T') FAILED $name (exit $rc)" | tee -a "$T"; exit 1; }
  echo "$(date '+%T') done $name $(( $(date +%s) - t0 )) s" | tee -a "$T"; }
export PRODUCT=1 OSMAC_DATA="$C/data"; [ -d "$REPO/data/sync" ] && export SEED_SYNC="$REPO/data/sync"
echo "clean build of $(git -C "$C" rev-parse --short HEAD) in $C${RESUME:+ (resumed)}" | tee -a "$T"
step fetch "$C/scripts/build-all.sh" fetch
# Syphon's source: build-syphon.sh expects work/src/syphon at SYPHON_REF (no stage clones it)
step syphon-src bash -c "source '$C/pins.env'; git clone -q \"\$SYPHON_URL\" '$C/work/src/syphon' && git -C '$C/work/src/syphon' -c advice.detachedHead=false checkout -q \"\$SYPHON_REF\""
step syphon "$C/scripts/p3a/build-syphon.sh"
# Qt before OpenSpace: PRODUCT=1 sets OPENSPACE_USE_SYSTEM_QT=ON, and its configure needs work/build/qt
step qt "$C/scripts/p5b/build-qt.sh"
step build-all "$C/scripts/build-all.sh" mesa vkloader mpv openspace tools
step launcher "$C/packaging/build-launcher.sh"
step bundle "$C/packaging/make-bundle.sh" "$C/work/dist/clean"
step sign "$C/packaging/sign.sh" "$C/work/dist/clean" -
echo "$(date '+%F %T') all done; du: $(du -sh "$C" | cut -f1)" | tee -a "$T"
