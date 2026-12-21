#!/bin/bash
# Builds OpenSpace.app from the product build (P6 step 5). A script, not hand steps.
#
# usage: packaging/make-bundle.sh <out folder>
#   makes <out folder>/OpenSpace.app (replacing one already there), then runs
#   packaging/check-bundle.sh on it. Copies by an allow-list, never "everything in bin/".
#
# Inputs (PRODUCT=1 scripts/build-all.sh, then the vkloader stage):
#   work/src/OpenSpace-product      the show binary (bin/OpenSpace), CEF (bin/Frameworks),
#                                   the read-only base (data, config, shaders, scripts, modules)
#   work/prefix/mesa                libEGL, libgallium, libvulkan_kosmickrisp (KosmicKrisp ICD)
#   work/prefix/vulkan-loader       libvulkan.1.dylib (pinned, built for the floor)
#   work/prefix/mpv-product         libmpv (ffmpeg and the rest linked in, LGPL)
#   work/prefix/syphon              Syphon.framework
#   work/build/openspace-launcher-product  the launcher (step 6), when it exists
# Env: REPORT_DIR (where check-bundle-<id>.txt goes; default: the current stage's reports
# folder, see check-bundle.sh), BUNDLE_ID (default com.davidpentecost.openspace-mac, D4; the start apps add .desktop and .dome), SRC, WORK.
#
# Install names: every library is renamed @rpath/<name>; the executables get the rpath
# @executable_path/../Frameworks and loose libraries @loader_path; every absolute path into
# the work tree, Homebrew or /usr/local is removed. Changed files get a plain ad hoc
# signature so the app can run before packaging/sign.sh signs it properly.
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
WORK="${WORK:-$REPO/work}"
. "$REPO/pins.env"
OUTDIR=${1:?usage: make-bundle.sh <out folder>}
SRC="${SRC:-$WORK/src/OpenSpace-product}"
MESA="$WORK/prefix/mesa"; VKL="$WORK/prefix/vulkan-loader"; MPV="$WORK/prefix/mpv-product"
SYPHON="$WORK/prefix/syphon/Syphon.framework"
LAUNCHER="${LAUNCHER:-$WORK/build/openspace-launcher-product/OpenSpaceLauncher}"
BUNDLE_ID="${BUNDLE_ID:-com.davidpentecost.openspace-mac}"   # D4 (Dave, 2 Dec, on the consultant's suggestion)
COMMIT=$(git -C "$REPO" rev-parse --short HEAD)
OSCOMMIT=$(git -C "$SRC" rev-parse --short HEAD 2>/dev/null || echo unknown)
VERSION="0.8.0"

grep -qE '^openspace-(product|gui) ' "$SRC/bin/OpenSpace.build" || {
  echo "$SRC/bin/OpenSpace is not a product build ($(cat "$SRC/bin/OpenSpace.build"))" >&2; exit 1; }
for f in "$SRC/bin/OpenSpace" "$SRC/bin/Frameworks/Chromium Embedded Framework.framework" \
         "$MESA/lib/libEGL.1.dylib" "$MESA/lib/libvulkan_kosmickrisp.dylib" \
         "$VKL/lib/libvulkan.1.dylib" "$MPV/lib/libmpv.2.dylib" "$SYPHON"; do
  [ -e "$f" ] || { echo "missing: $f" >&2; exit 1; }
done

mkdir -p "$OUTDIR"
APP="$(cd "$OUTDIR" && pwd)/OpenSpace.app"
rm -rf "$APP"
C="$APP/Contents"; FW="$C/Frameworks"; RES="$C/Resources"; BASE="$RES/OpenSpace"
mkdir -p "$C/MacOS" "$FW" "$BASE" "$RES/vulkan/icd.d"

# --- executables -----------------------------------------------------------------------
ditto "$SRC/bin/OpenSpace" "$C/MacOS/OpenSpace"
NODE="$SRC/modules/webgui/ext/nodejs/node"
ditto "$NODE" "$C/MacOS/node"   # the web UI's Node.js (22.15.0, patch 0022)
if [ -x "$LAUNCHER" ]; then
  ditto "$LAUNCHER" "$C/MacOS/OpenSpaceLauncher"; EXEC=OpenSpaceLauncher
else
  echo "note: no launcher at $LAUNCHER (step 6); the app starts the show binary directly"
  EXEC=OpenSpace
fi

# --- frameworks and libraries ----------------------------------------------------------
for x in "Chromium Embedded Framework.framework" "OpenSpace Helper.app" "OpenSpace Helper (Alerts).app" \
         "OpenSpace Helper (GPU).app" "OpenSpace Helper (Plugin).app" "OpenSpace Helper (Renderer).app"; do
  ditto "$SRC/bin/Frameworks/$x" "$FW/$x"
done
ditto "$SYPHON" "$FW/Syphon.framework"
GALLIUM=$(basename "$(ls "$MESA"/lib/libgallium-*.dylib | head -1)")
cp "$MESA/lib/libEGL.1.dylib" "$MESA/lib/$GALLIUM" "$MESA/lib/libvulkan_kosmickrisp.dylib" "$FW/"
cp "$(cd "$VKL/lib" && pwd -P)/$(readlink "$VKL/lib/libvulkan.1.dylib" || echo libvulkan.1.dylib)" "$FW/libvulkan.1.dylib"
cp "$(cd "$MPV/lib" && pwd -P)/libmpv.2.dylib" "$FW/libmpv.2.dylib"
chmod u+w "$FW"/*.dylib

# --- the read-only base: Contents/Resources/OpenSpace (step 4) ----------------------------
cp "$SRC/openspace.cfg" "$BASE/"
cp "$REPO/packaging/openspace.cfg.override" "$BASE/openspace.cfg.override"
for d in data config shaders scripts; do ditto "$SRC/$d" "$BASE/$d"; done
rm -f "$BASE"/data/test*.jpg
# modules: shaders, Lua scripts and GDAL's data only (no sources, no build files)
( cd "$SRC" && find modules \( -path '*/shaders/*' -o -path '*/scripts/*' -o -path 'modules/globebrowsing/gdal_data/*' \) \
    -type f -not -name '.gitignore' -print0 ) |
  while IFS= read -r -d '' f; do mkdir -p "$BASE/$(dirname "$f")"; cp "$SRC/$f" "$BASE/$f"; done
mkdir -p "$BASE/modules/webgui/ext/nodejs"
cp "$SRC/modules/webgui/ext/nodejs/version.txt" "$BASE/modules/webgui/ext/nodejs/" 2>/dev/null || true
ln -s ../../../../../../MacOS/node "$BASE/modules/webgui/ext/nodejs/node"
[ -x "$BASE/modules/webgui/ext/nodejs/node" ] || { echo "node symlink does not resolve" >&2; exit 1; }
cp "$REPO/packaging/SWITCHES.md" "$RES/SWITCHES.txt"
# P7e: a build with the in-window GUI (openspace-gui) doesn't open the control page in Safari:
# without open-ui.sh, the launcher (patch 0036) and the start apps skip it
if grep -q '^openspace-gui ' "$SRC/bin/OpenSpace.build"; then
  GUI=1; DOME_CONFIG=dome-gui.json
else
  GUI=0; DOME_CONFIG=dome-preview.json
  cp "$REPO/packaging/open-ui.sh" "$RES/open-ui.sh"; chmod +x "$RES/open-ui.sh"
fi
# the shipped profiles (step 7; packaging/make-profiles.py) and window configs: read-only
# inside the bundle and without the window editor's "generator" stamp, so its Edit is greyed.
# The live dome is the Syphon-only config: the shared build has no NDI (D1)
cp "$REPO"/packaging/profiles/*.profile "$BASE/data/profiles/"
# In a GUI build (P7e), the Syphon and render configs have the GUI in a window of its own, so
# it is never in the dome picture
if [ "$GUI" = 1 ]; then CONFIGS="authoring dome-preview dome-gui dome-gui-syphon render-4096-gui"
else CONFIGS="authoring dome-preview fisheye_2048_1k_p20_lg_syphon fisheye_4096_2k_render"; fi
for c in $CONFIGS; do
  cp "$REPO/configs/$c.json" "$BASE/config/$c.json"
done
if grep -l '"generator"' "$BASE"/config/*.json "$BASE"/config/*/*.json 2>/dev/null | grep -E 'authoring|dome-preview|dome-gui|lg_syphon|4096_2k_render|render-4096'; then
  echo "a shipped config has a generator stamp (the window editor could save over it)" >&2; exit 1
fi
# the app icon, from OpenSpace's own PNG
ICONSET="$(mktemp -d)/OpenSpace.iconset"; mkdir -p "$ICONSET"
for z in 16 32 128 256 512; do
  sips -z $z $z "$SRC/data/openspace-icon.png" --out "$ICONSET/icon_${z}x${z}.png" >/dev/null
  sips -z $((z*2)) $((z*2)) "$SRC/data/openspace-icon.png" --out "$ICONSET/icon_${z}x${z}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$RES/OpenSpace.icns"

# --- the Vulkan driver manifest, its library path relative to the manifest --------------
API=$(/usr/bin/python3 -I -c 'import json,sys,glob; print(json.load(open(glob.glob(sys.argv[1]+"/share/vulkan/icd.d/*.json")[0]))["ICD"]["api_version"])' "$MESA")
cat > "$RES/vulkan/icd.d/kosmickrisp_icd.json" <<EOF
{
    "ICD": {
        "api_version": "$API",
        "library_path": "../../../Frameworks/libvulkan_kosmickrisp.dylib"
    },
    "file_format_version": "1.0.1"
}
EOF

# --- install names --------------------------------------------------------------------
outside() { case "$1" in /Users/*|/opt/homebrew*|/usr/local*|"$REPO"*) return 0 ;; *) return 1 ;; esac; }
fix_macho() {  # fix_macho <file> <rpath to add>
  local real=$1 add=$2 dep r changed=0 f
  # otool reads "name(member)" as an archive member: work on a link without parentheses
  f="$TMPL/$(basename "$real" | tr -d '()' | tr ' ' _)"; ln -sf "$real" "$f"
  if otool -D "$f" | tail -n +2 | grep -q .; then
    local id; id=$(otool -D "$f" | tail -n +2 | head -1)
    if outside "$id"; then install_name_tool -id "@rpath/$(basename "$id")" "$f" 2>/dev/null; changed=1; fi
  fi
  while read -r dep; do
    if outside "$dep"; then install_name_tool -change "$dep" "@rpath/$(basename "$dep")" "$f" 2>/dev/null; changed=1; fi
  done < <(otool -L "$f" | tail -n +2 | awk '{print $1}')
  while read -r r; do
    if outside "$r"; then install_name_tool -delete_rpath "$r" "$f" 2>/dev/null; changed=1; fi
  done < <(otool -l "$f" | awk '/cmd LC_RPATH/{getline; getline; print $2}')
  if [ -n "$add" ] && ! otool -l "$f" | awk '/cmd LC_RPATH/{getline; getline; print $2}' | grep -qx "$add"; then
    install_name_tool -add_rpath "$add" "$f" 2>/dev/null; changed=1
  fi
  if [ $changed = 1 ]; then codesign --force --sign - "$real" 2>/dev/null; fi
  rm -f "$f"
}
TMPL=$(mktemp -d)
for f in "$C/MacOS/OpenSpace" "$C/MacOS/$EXEC"; do fix_macho "$f" "@executable_path/../Frameworks"; done
for f in "$FW"/*.dylib; do fix_macho "$f" "@loader_path"; done
# the CEF helpers: the product's build rpath (the work tree's Mesa) removed, nothing added
for h in "$FW"/OpenSpace\ Helper*.app; do fix_macho "$h/Contents/MacOS/$(basename "$h" .app)" ""; done

# --- Info.plist -----------------------------------------------------------------------
NREV=$(git -C "$REPO" rev-list --count HEAD)
cat > "$C/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key><string>en</string>
    <key>CFBundleExecutable</key><string>$EXEC</string>
    <key>CFBundleIconFile</key><string>OpenSpace</string>
    <key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
    <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
    <key>CFBundleName</key><string>OpenSpace</string>
    <key>CFBundleDisplayName</key><string>OpenSpace</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>$VERSION</string>
    <key>CFBundleVersion</key><string>$VERSION.$NREV</string>
    <key>LSMinimumSystemVersion</key><string>$MACOS_FLOOR</string>
    <key>LSArchitecturePriority</key><array><string>arm64</string></array>
    <key>NSHighResolutionCapable</key><true/>
    <key>NSHumanReadableCopyright</key><string>Unofficial macOS port of OpenSpace (MIT), upstream $OPENSPACE_REF; port $COMMIT</string>
    <key>OSMacPortCommit</key><string>$COMMIT</string>
    <key>OSMacOpenSpaceTree</key><string>$OSCOMMIT</string>
</dict>
</plist>
EOF
plutil -lint "$C/Info.plist" >/dev/null

# --- Qt for the launcher (step 6): copied by script, not macdeployqt (vcpkg's Qt names its
# frameworks "@rpath/QtCore", which macdeployqt cannot resolve, and macdeployqt trips over
# CEF's framework). The four frameworks get the usual names
# (@rpath/QtCore.framework/Versions/A/QtCore), which the plugins already use; their loose
# libraries go beside them in Frameworks/; the plugins go to PlugIns/ (qt.conf).
if [ "$EXEC" = OpenSpaceLauncher ]; then
  QT="$WORK/build/qt/arm64-osx-dynamic"; QTM="QtCore QtGui QtWidgets QtNetwork"
  for m in $QTM; do
    rsync -a --exclude=Headers --exclude='*.prl' --exclude='*_debug*' "$QT/lib/$m.framework/" "$FW/$m.framework/"
    rm -rf "$FW/$m.framework/Versions/A/Headers" "$FW/$m.framework/Headers"
  done
  mkdir -p "$C/PlugIns/platforms" "$C/PlugIns/styles" "$C/PlugIns/imageformats"
  cp "$QT/Qt6/plugins/platforms/libqcocoa.dylib" "$C/PlugIns/platforms/"
  cp "$QT/Qt6/plugins/styles/libqmacstyle.dylib" "$C/PlugIns/styles/"
  cp "$QT/Qt6/plugins/imageformats/"libq*.dylib "$C/PlugIns/imageformats/"
  printf '[Paths]\nPlugins = PlugIns\n' > "$RES/qt.conf"
  qtfix() {  # qtfix <file>: Qt's own names to the framework form, then the usual fix_macho
    local f=$1 link dep m
    link="$TMPL/qt-$(basename "$f")"; ln -sf "$f" "$link"
    for m in $QTM; do
      otool -D "$link" | tail -n +2 | grep -qx "@rpath/$m" && install_name_tool -id "@rpath/$m.framework/Versions/A/$m" "$f" 2>/dev/null
      otool -L "$link" | tail -n +2 | awk '{print $1}' | grep -qx "@rpath/$m" &&
        install_name_tool -change "@rpath/$m" "@rpath/$m.framework/Versions/A/$m" "$f" 2>/dev/null
    done
    rm -f "$link"
  }
  # the loose libraries the frameworks load (found from their own load commands)
  for m in $QTM; do
    ln -sf "$FW/$m.framework/Versions/A/$m" "$TMPL/qtl"
    for dep in $(otool -L "$TMPL/qtl" | tail -n +2 | awk '{print $1}' | grep '^@rpath/lib'); do
      n=${dep#@rpath/}; [ -e "$FW/$n" ] || { cp "$QT/lib/$n" "$FW/$n"; chmod u+w "$FW/$n"; fix_macho "$FW/$n" "@loader_path"; }
    done
  done
  for m in $QTM; do qtfix "$FW/$m.framework/Versions/A/$m"; fix_macho "$FW/$m.framework/Versions/A/$m" ""; codesign --force --sign - "$FW/$m.framework/Versions/A/$m" 2>/dev/null; done
  for f in "$C"/PlugIns/*/*.dylib; do
    ln -sf "$f" "$TMPL/qp"
    for r in $(otool -l "$TMPL/qp" | awk '/cmd LC_RPATH/{getline; getline; print $2}'); do install_name_tool -delete_rpath "$r" "$f" 2>/dev/null; done
    install_name_tool -add_rpath "@loader_path/../../Frameworks" "$f" 2>/dev/null
    codesign --force --sign - "$f" 2>/dev/null
  done
  qtfix "$C/MacOS/OpenSpaceLauncher"; codesign --force --sign - "$C/MacOS/OpenSpaceLauncher" 2>/dev/null
fi

# --- the two start apps beside it (step 7): no launcher, a fixed profile and window --------
start_app() {  # start_app <name> <id suffix> <profile> <config>
  local A="$OUTDIR/$1.app"
  rm -rf "$A"; mkdir -p "$A/Contents/MacOS" "$A/Contents/Resources"
  # the script in Resources, run by a compiled stub (P6a review A2: no script as the main
  # executable)
  sed -e "s|@PROFILE@|$3|g" -e "s|@CONFIG@|$4|g" "$REPO/packaging/start-app.sh" > "$A/Contents/Resources/start.sh"
  chmod +x "$A/Contents/Resources/start.sh"
  /usr/bin/clang -arch arm64 -mmacosx-version-min="$MACOS_FLOOR" -O2 -Wall -Werror \
    -o "$A/Contents/MacOS/start" "$REPO/packaging/start-stub.c"
  codesign --force --sign - "$A/Contents/MacOS/start" 2>/dev/null
  cp "$RES/OpenSpace.icns" "$A/Contents/Resources/OpenSpace.icns"
  cat > "$A/Contents/Info.plist" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key><string>start</string>
    <key>CFBundleIconFile</key><string>OpenSpace</string>
    <key>CFBundleIdentifier</key><string>$BUNDLE_ID.$2</string>
    <key>CFBundleName</key><string>$1</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>$VERSION</string>
    <key>CFBundleVersion</key><string>$VERSION.$NREV</string>
    <key>LSMinimumSystemVersion</key><string>$MACOS_FLOOR</string>
    <key>NSAppleEventsUsageDescription</key><string>$1 shows OpenSpace's control page in Safari.</string>
</dict>
</plist>
PL
  plutil -lint "$A/Contents/Info.plist" >/dev/null
}
start_app "OpenSpace Desktop" desktop desktop authoring.json
start_app "OpenSpace Dome" dome dome "$DOME_CONFIG"

# --- README and licences (step 8.1) ---------------------------------------------------------
# P8r: figures still to be measured are marked PENDING-P8R in the README; such a bundle is for
# measuring only (ALLOW_PENDING=1), never for the transfer to the Air.
if grep -q "PENDING-P8R" "$REPO/packaging/README.md" && [ "${ALLOW_PENDING:-0}" != 1 ]; then
    echo "make-bundle: packaging/README.md still has PENDING-P8R; set ALLOW_PENDING=1 for a measuring build" >&2; exit 1
fi
sed -e "s|@AIR_LINE@|${AIR_LINE:-}|" \
    -e "s|@REPORT_LINE@|${REPORT_LINE:-E-mail dave.pentecost@gmail.com.}|" \
    "$REPO/packaging/README.md" > "$RES/README.md"
cp "$RES/README.md" "$OUTDIR/README.md"
"$REPO/packaging/licences.sh" "$APP"

echo "made $APP ($(du -sh "$APP" | cut -f1)); executable $EXEC; bundle id $BUNDLE_ID"
"$REPO/packaging/check-bundle.sh" "$OUTDIR" "${CHECK_ID:-$(basename "$OUTDIR")}"  # all three apps
