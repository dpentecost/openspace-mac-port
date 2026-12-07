#!/bin/bash
# Builds the Qt launcher for the app bundle (P6 step 6, option S): OpenSpace with the launcher
# on (patch 0036 makes it start the show binary beside it as a new process), linked against the DYNAMIC Qt 6
# frameworks of scripts/p5b/build-qt.sh, never a static Qt (LGPL).
#
# Why a source copy: OpenSpace's CMakeLists.txt puts bin/ in the source folder, so a second
# build of the product tree would overwrite the show binary. The copy,
# work/src/OpenSpace-launcher-product, is refreshed from work/src/OpenSpace-product each time.
# Output: work/build/openspace-launcher-product/OpenSpaceLauncher (make-bundle.sh takes it).
# Never run while a measured block runs.
set -eu
REPO="$(cd "$(dirname "$0")/.." && pwd)"; WORK="$REPO/work"
MAIN="$WORK/src/OpenSpace-product"; SRC="$WORK/src/OpenSpace-launcher-product"
BDIR="$WORK/build/openspace-launcher-product"
[ -d "$WORK/build/qt/arm64-osx-dynamic/lib/QtWidgets.framework" ] || {
  echo "no dynamic Qt in work/build/qt (scripts/p5b/build-qt.sh)" >&2; exit 1; }
mkdir -p "$SRC"
rsync -a --delete --exclude=/bin --exclude=/user --exclude=/cache --exclude=.git "$MAIN/" "$SRC/"
git -C "$MAIN" rev-parse HEAD > "$SRC/OSMAC_SOURCE_COMMIT"
t0=$(date +%s)
PRODUCT=1 LAUNCHER=1 OS_TREE=OpenSpace-launcher-product BUILD_NAME=openspace-launcher-product \
  "$REPO/scripts/build-all.sh" openspace
cp "$SRC/bin/OpenSpace" "$BDIR/OpenSpaceLauncher"
echo "launcher: $(( $(date +%s) - t0 )) s; $(du -h "$BDIR/OpenSpaceLauncher" | cut -f1); source $(cut -c1-7 "$SRC/OSMAC_SOURCE_COMMIT")"
otool -L "$BDIR/OpenSpaceLauncher" | grep -i qt
