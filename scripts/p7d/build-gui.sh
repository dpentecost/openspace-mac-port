#!/bin/bash
# P7d step 6: OpenSpace with the in-window GUI (the CefWebGui module), for measurement only.
# Nothing from it goes into 0.7.1 (P7d kickoff).
#
# Like packaging/build-launcher.sh, it builds a source copy, so that the product tree and its
# bin/ are untouched:
#   work/src/OpenSpace-gui       refreshed from work/src/OpenSpace-product each time
#   work/build/openspace-gui     the build folder (CEFWEBGUI on, the rest as the product's)
# Then the bundle: SRC=work/src/OpenSpace-gui packaging/make-bundle.sh work/dist/p7d-gui
# (ad hoc signed by packaging/sign.sh).
# The module's shaders load from the source copy (modules/cefwebgui/shaders), never the
# product tree's. Never run while a measured block runs.
set -eu
REPO="$(cd "$(dirname "$0")/../.." && pwd)"; WORK="$REPO/work"
MAIN="$WORK/src/OpenSpace-product"; SRC="$WORK/src/OpenSpace-gui"
mkdir -p "$SRC"
rsync -a --delete --exclude=/bin --exclude=/user --exclude=/cache --exclude=.git "$MAIN/" "$SRC/"
git -C "$MAIN" rev-parse HEAD > "$SRC/OSMAC_SOURCE_COMMIT"
# CEF's binary distribution as the product build has it, so configure downloads nothing
mkdir -p "$WORK/build/openspace-gui/modules/webbrowser/ext"
[ -d "$WORK/build/openspace-gui/modules/webbrowser/ext/cef" ] || \
  cp -cR "$WORK/build/openspace-product/modules/webbrowser/ext/cef" "$WORK/build/openspace-gui/modules/webbrowser/ext/"
t0=$(date +%s)
PRODUCT=1 EXTRA_ON=CEFWEBGUI OS_TREE=OpenSpace-gui BUILD_NAME=openspace-gui \
  "$REPO/scripts/build-all.sh" openspace
echo "gui build: $(( $(date +%s) - t0 )) s; source $(cut -c1-7 "$SRC/OSMAC_SOURCE_COMMIT")"
du -sh "$WORK/build/openspace-gui" "$SRC"
