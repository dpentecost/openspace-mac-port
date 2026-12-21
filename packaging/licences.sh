#!/bin/bash
# Builds the licence texts for the app bundle from the sources, not by hand (P6 step 8.1).
#
# usage: packaging/licences.sh <OpenSpace.app>
#   writes <app>/Contents/Resources/LICENSES/<component>/... and <app>/Contents/Resources/
#   LICENSES.md, and a copy of LICENSES.md beside the app (for the DMG). Then checks that every
#   Mach-O in the bundle maps to a component with its licence text; prints any unmatched file
#   and exits 1 if there is one. These are notes for Dave, not legal advice.
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"; WORK="$REPO/work"
. "$REPO/pins.env"
APP=$(cd "${1:?usage: licences.sh <OpenSpace.app>}" && pwd)
OS="$WORK/src/OpenSpace-product"
VI="$WORK/build/vcpkg-installed-product/arm64-osx-floor/share"
MD="$WORK/build/mpv-deps-product/arm64-osx-floor/share"
QT="$WORK/build/qt/arm64-osx-dynamic/share"
CEF=$(ls -d "$WORK"/build/openspace-product/modules/webbrowser/ext/cef/cef_binary_* | head -1)
NODE_TGZ="$WORK/build/vcpkg-assets/$(awk '$2 ~ /^node-v.*-darwin-arm64.tar.gz$/ {print $1}' "$REPO/vcpkg-assets.txt")"
# the versions in the table, read from the build and the pins, never typed (P7c: 0.7.0.337 shipped
# Qt 6.12.0, Vulkan loader 1.4.370 and Node.js 22.23.5 under stale typed numbers)
pinver() {  # pinver <VAR>: the "# vX.Y.Z" note on that pin's line in pins.env
  local v; v=$(sed -nE "s/^$1=[0-9a-f]+ +# v([0-9][0-9.]*).*/\1/p" "$REPO/pins.env" | head -1)
  [ -n "$v" ] || { echo "licences.sh: no version note on $1 in pins.env" >&2; exit 1; }; echo "$v"
}
QT_VER=$(sed -nE 's/.*"versionInfo": "([0-9.]+)(#[0-9]+)?".*/\1/p' "$QT/qtbase/vcpkg.spdx.json" | head -1)
[ -n "$QT_VER" ] || { echo "licences.sh: no Qt version in $QT/qtbase/vcpkg.spdx.json" >&2; exit 1; }
VULKAN_LOADER_VER=$(pinver VULKAN_LOADER_REF); MPV_VER=$(pinver MPV_REF); LIBPLACEBO_VER=$(pinver LIBPLACEBO_REF)
NODE_VER=$(awk '$2 ~ /^node-v.*-darwin-arm64.tar.gz$/ {print $2}' "$REPO/vcpkg-assets.txt" | sed -nE 's/^node-v([0-9.]+)-darwin-arm64\.tar\.gz$/\1/p')
CEF_VER=$(basename "$CEF" | sed -nE 's/^cef_binary_([0-9.]+)\+g[0-9a-f]+\+chromium-([0-9.]+)_macosarm64$/CEF \1, Chromium \2/p')
[ -n "$NODE_VER" ] && [ -n "$CEF_VER" ] || { echo "licences.sh: no Node.js or CEF version" >&2; exit 1; }
L="$APP/Contents/Resources/LICENSES"
rm -rf "$L"; mkdir -p "$L"
COMMIT=$(git -C "$REPO" rev-parse --short HEAD)
# the release this build is published as: v<CFBundleVersion>, e.g. v0.6.0.248 (P6 review B3)
TAG="v$(/usr/libexec/PlistBuddy -c "Print :CFBundleVersion" "$APP/Contents/Info.plist")"

put() {  # put <component> <file> [<name>]
  mkdir -p "$L/$1"; cp "$2" "$L/$1/${3:-$(basename "$2")}"
}
vcpkg_copyrights() {  # vcpkg_copyrights <component> <share dir> [ports...]: every port's copyright
  local comp=$1 share=$2; shift 2
  local ports=("$@"); [ ${#ports[@]} -eq 0 ] && ports=($(ls "$share"))
  for p in "${ports[@]}"; do
    [ -f "$share/$p/copyright" ] && put "$comp" "$share/$p/copyright" "$p.txt"
  done
  return 0
}

# --- the texts ---
put openspace "$OS/LICENSE.md"; put openspace "$OS/THIRD_PARTY_LICENSES.md"
vcpkg_copyrights openspace-vcpkg-ports "$VI"
put mesa "$WORK/src/mesa/docs/license.rst"
put glfw "$WORK/src/glfw/LICENSE.md"
put sgct "$VI/sgct/copyright" LICENSE.md   # the pinned port's own copy (vcpkg share); identical to SGCT's LICENSE.md
put syphon "$WORK/src/syphon/License.txt"
put vulkan-loader "$WORK/src/Vulkan-Loader/LICENSE.txt"
for f in "$WORK"/src/Vulkan-Loader/LICENSES/*.txt; do put vulkan-loader "$f"; done
put cef "$CEF/LICENSE.txt"
cat > "$L/cef/CHROMIUM-CREDITS.txt" <<'EOF'
Chromium's credits (the licences of every component Chromium uses) are built into the
Chromium Embedded Framework and are shown at chrome://credits in any browser view.
The CEF binary distribution used here ships no separate credits file.
EOF
put qt "$QT/qtbase/copyright" qtbase-copyright.txt
vcpkg_copyrights qt-libraries "$QT" double-conversion libb2 pcre2 libpng md4c zlib
mkdir -p "$L/nodejs"; tar -xzf "$NODE_TGZ" -O "$(tar -tzf "$NODE_TGZ" | grep -E '^[^/]+/LICENSE$')" > "$L/nodejs/LICENSE"
put mpv "$WORK/src/mpv/Copyright"; put mpv "$WORK/src/mpv/LICENSE.LGPL"
put libplacebo "$WORK/src/libplacebo/LICENSE"
vcpkg_copyrights mpv-libraries "$MD"
cat "$WORK/logs/ffmpeg-license.txt" > "$L/mpv-libraries/ffmpeg-configure-license.txt" 2>/dev/null || true
put openspace-mac-port "$REPO/LICENSE"; put openspace-mac-port "$REPO/packaging/SWITCHES.md"

# --- LICENSES.md ---
ver() { git -C "$1" describe --tags --always 2>/dev/null || echo "?"; }
cat > "$APP/Contents/Resources/LICENSES.md" <<EOF
# OpenSpace for macOS (unofficial port): licences and notices

This app is an **unofficial macOS port** of OpenSpace (https://www.openspaceproject.com),
upstream commit \`$OPENSPACE_REF\`, port release \`$TAG\` (port commit \`$COMMIT\`).
The port's own patches, scripts and packaging are MIT-licensed (\`LICENSES/openspace-mac-port/LICENSE\`).
The full texts are in the
\`LICENSES\` folder beside this file, one folder per component.

| Component | Version | Licence | Texts |
|---|---|---|---|
| The macOS port's own patches, scripts and packaging | \`$TAG\` | MIT | \`openspace-mac-port/\` |
| OpenSpace | upstream \`${OPENSPACE_REF:0:10}\` + the port's patches | MIT (and its own third-party notices) | \`openspace/\` |
| hn-88's OpenSpace-compat (fp64 emulation) | \`${COMPAT_REF:0:10}\` | MIT (OpenSpace's licence header in the files it adds) | \`openspace/\` |
| KCollins's Gaussian splatting module (OpenSpace PR 4402, not merged upstream; P7g) | PR 4402 + the port's patches 0053–0054 | MIT (OpenSpace's licence header in its files) | \`openspace/\` |
| ERFA (the IAU's SOFA routines for the Earth's orientation) | 2.0.1 | BSD-3-Clause | \`openspace-vcpkg-ports/erfa.txt\` |
| The libraries built into OpenSpace (vcpkg ports: GDAL, curl, OpenSSL, PROJ, …) | per port | per port | \`openspace-vcpkg-ports/\` |
| GLFW | \`${GLFW_REF:0:10}\` | zlib | \`glfw/\` |
| SGCT | \`${SGCT_REF:0:10}\` | BSD-3-Clause | \`sgct/\` |
| Mesa (KosmicKrisp, Zink, EGL) | \`${MESA_REF:0:10}\` | MIT and others per file | \`mesa/\` |
| Vulkan loader | $VULKAN_LOADER_VER | Apache-2.0 | \`vulkan-loader/\` |
| Syphon | \`${SYPHON_REF:0:10}\` | BSD-2-Clause | \`syphon/\` |
| Chromium Embedded Framework / Chromium | $CEF_VER | BSD-3-Clause, plus Chromium's credits | \`cef/\` |
| Qt (launcher only) | $QT_VER | **LGPL-3.0** (dynamic frameworks) | \`qt/\`, \`qt-libraries/\` |
| Node.js (web UI server) | $NODE_VER | MIT, plus its bundled dependencies | \`nodejs/\` |
| mpv (libmpv, video) | $MPV_VER, built \`-Dgpl=false\` | **LGPL-2.1+** | \`mpv/\` |
| libplacebo | $LIBPLACEBO_VER | **LGPL-2.1+** | \`libplacebo/\` |
| FFmpeg (LGPL features only), libass, FreeType, FriBidi, HarfBuzz, … (inside libmpv) | per port | **LGPL-2.1+** and permissive | \`mpv-libraries/\` |

## Data

OpenSpace downloads its data when a scene needs it, from the OpenSpace project's servers and
from the original providers. That data keeps its own terms:

- **SPICE kernels** (NASA/NAIF, JPL ephemerides): public. https://naif.jpl.nasa.gov
- **Digital Universe** (American Museum of Natural History): see https://www.amnh.org/research/hayden-planetarium/digital-universe
- **Esri** basemaps and imagery: Esri's terms of use, https://www.esri.com/en-us/legal/terms/full-master-agreement
- **NASA Trek** (Moon, Mars and other bodies): NASA's terms, https://trek.nasa.gov
- Other layers name their provider in OpenSpace's layer descriptions.

## The LGPL libraries (Qt, mpv, libplacebo, FFmpeg and FriBidi)

- They are used under the GNU Lesser General Public License (Qt: version 3; the others:
  version 2.1 or later). The licence texts are in \`LICENSES/qt\` and \`LICENSES/mpv\`.
- Qt is in \`Contents/Frameworks/Qt*.framework\` and \`Contents/PlugIns\`; mpv, libplacebo,
  FFmpeg and FriBidi are in \`Contents/Frameworks/libmpv.2.dylib\`.
- FFmpeg, libass, FreeType, FriBidi, HarfBuzz and libplacebo are built into libmpv (there are
  no separate FFmpeg libraries in the app), so libmpv is replaced as a whole: build it from the
  offered sources, with your changes, and put it in place of \`libmpv.2.dylib\`.
- **You may replace these libraries with your own builds.** Replace the file in the app, then
  re-sign the app ad hoc so macOS runs it: \`codesign --force --deep --sign - OpenSpace.app\`.
- **The exact sources:** the pinned commits (\`pins.env\`), the vcpkg port versions, and the
  port's own patches and build scripts are at **https://github.com/dpentecost/openspace-mac-port**,
  in the release tagged **\`$TAG\`** (port commit \`$COMMIT\`), with an archive of the exact
  sources of the LGPL libraries attached to that release.
  Qt $QT_VER's source is also at https://download.qt.io/archive/qt/${QT_VER%.*}/$QT_VER/.

## NDI

This build does **not** include NDI. (The port's own developer builds can send NDI; the NDI
runtime is not redistributed here.)
EOF
cp "$APP/Contents/Resources/LICENSES.md" "$(dirname "$APP")/LICENSES.md"

# --- the check: every Mach-O maps to a component with its texts ---
unmatched=0; n=0
while IFS= read -r -d '' f; do
  file -b "$f" | grep -q Mach-O || continue
  n=$((n + 1)); r=${f#"$APP"/Contents/}
  case "$r" in
    MacOS/OpenSpace|MacOS/OpenSpaceLauncher) c="openspace openspace-vcpkg-ports glfw sgct" ;;
    MacOS/node) c=nodejs ;;
    "Frameworks/Chromium Embedded Framework.framework/"*|"Frameworks/OpenSpace Helper"*) c=cef ;;
    Frameworks/Syphon.framework/*) c=syphon ;;
    Frameworks/libEGL.1.dylib|Frameworks/libgallium-*|Frameworks/libvulkan_kosmickrisp.dylib) c=mesa ;;
    Frameworks/libvulkan.1.dylib) c=vulkan-loader ;;
    Frameworks/libmpv.2.dylib) c="mpv libplacebo mpv-libraries" ;;
    Frameworks/Qt*.framework/*|PlugIns/*) c=qt ;;
    Frameworks/libb2.*|Frameworks/libdouble-conversion.*|Frameworks/libpcre2-*|Frameworks/libpng16.*|Frameworks/libmd4c.*|Frameworks/libz.*) c=qt-libraries ;;
    *) c="" ;;
  esac
  ok=1; [ -n "$c" ] || ok=0
  for x in $c; do [ -n "$(ls -A "$L/$x" 2>/dev/null)" ] || ok=0; done
  [ $ok = 1 ] || { echo "UNMATCHED: $r"; unmatched=$((unmatched + 1)); }
done < <(find "$APP/Contents" -type f -print0)
echo "licences: $n Mach-O files, $unmatched unmatched; $(find "$L" -type f | wc -l | tr -d ' ') licence files in $(ls "$L" | wc -l | tr -d ' ') components"
[ $unmatched = 0 ]
