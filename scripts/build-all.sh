#!/bin/bash
# Build the whole OpenSpace macOS stack from a clean checkout of this repository:
# Mesa (KosmicKrisp + Zink + EGL), GLFW and SGCT (as vcpkg overlay ports) and
# OpenSpace with hn-88's fp64 emulation and the df64 `precise` fix.
#
# Usage: scripts/build-all.sh [stage ...]
#   stages: fetch mesa vkloader mpv openspace tools   (default: all, in order)
# Environment:
#   WORK        work tree (default: <repo>/work; ignored by git)
#   BUILD_TYPE  OpenSpace CMake build type (default RelWithDebInfo)
#   BUILD_NAME  build folder under $WORK/build (default openspace-$BUILD_TYPE)
#   DEV=1       also apply patches/dev (spike frame timing, optional GL debug context)
#   HIGH_DEBUG  ON/OFF for OPENSPACE_HIGH_DEBUG_MODE (default: OpenSpace's own default)
#   OSMAC_DATA  shared data folder for all work trees (default ~/openspace-mac-port/data)
#   SEED_SYNC   existing OpenSpace sync folder to clone (APFS copy-on-write) into $OSMAC_DATA/sync
#               when that does not exist yet
#   PRODUCT=1   the shared build (P6): OpenSpace in its own source tree, work/src/OpenSpace-product,
#               with patches/openspace only (no dev patches; DEV=1 refused), built into
#               build/openspace-product; vcpkg in build/vcpkg-{overlay,installed}-product with the
#               triplet triplets/arm64-osx-floor.cmake, and OpenSpace itself, for MACOS_FLOOR;
#               HANDOFF defaults to syphon (no NDI, D1). The developer build is untouched.
#   EXTRA_ON    modules to turn on besides the port's (a trial build: P7d step 6)
#   OS_TREE, VCPKG_TRIPLET, VCPKG_OVERLAY, VCPKG_INSTALLED   the parts PRODUCT=1 sets
#   MIRROR=1    every source from the port's mirrors (P7 step 3, tools/p7/mirror.sh), never the
#               network: git's URLs for the MIRROR_HOSTS (pins.env) are rewritten to
#               $MIRROR_DIR/<host>/... (submodules too), git may use local repositories only
#               (GIT_ALLOW_PROTOCOL=file), vcpkg's asset cache is filled from
#               $MIRROR_DIR/vcpkg-assets and vcpkg may not download (x-block-origin).
#               Each MIRROR_<source> in pins.env must exist first.
set -euo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
WORK="${WORK:-$REPO/work}"
BUILD_TYPE="${BUILD_TYPE:-RelWithDebInfo}"
# shellcheck source=../pins.env
source "$REPO/pins.env"
if [ "${PRODUCT:-0}" = 1 ]; then
    [ "${DEV:-0}" = 1 ] && { echo "PRODUCT=1 builds without the dev patches; unset DEV" >&2; exit 1; }
    : "${OS_TREE:=OpenSpace-product}" "${BUILD_NAME:=openspace-product}" "${HANDOFF:=syphon}"
    : "${VCPKG_TRIPLET:=arm64-osx-floor}"
    : "${VCPKG_OVERLAY:=$WORK/build/vcpkg-overlay-product}" "${VCPKG_INSTALLED:=$WORK/build/vcpkg-installed-product}"
    grep -q "set(VCPKG_OSX_DEPLOYMENT_TARGET $MACOS_FLOOR)" "$REPO/triplets/arm64-osx-floor.cmake" || {
        echo "triplets/arm64-osx-floor.cmake does not target MACOS_FLOOR=$MACOS_FLOOR" >&2; exit 1; }
fi
OS_TREE="${OS_TREE:-OpenSpace}"
BUILD_NAME="${BUILD_NAME:-openspace-$BUILD_TYPE}"
VCPKG_TRIPLET="${VCPKG_TRIPLET:-arm64-osx}"
VCPKG_OVERLAY="${VCPKG_OVERLAY:-$WORK/build/vcpkg-overlay}"
VCPKG_INSTALLED="${VCPKG_INSTALLED:-$WORK/build/vcpkg-installed}"
MPV_SUFFIX=""; [ "${PRODUCT:-0}" = 1 ] && MPV_SUFFIX="-product"
# LAUNCHER=1 (P6 step 6, with PRODUCT=1): OpenSpace with the Qt launcher, against the dynamic
# Qt frameworks; packaging/build-launcher.sh runs it on a source copy of its own
LAUNCHER_ONOFF=OFF; QT_PREFIX=""
[ "${LAUNCHER:-0}" = 1 ] && LAUNCHER_ONOFF=ON
if [ "${PRODUCT:-0}" = 1 ]; then
    # OPENSPACE_USE_SYSTEM_QT=ON (below) makes CMake find a Qt even without the launcher;
    # only the launcher links it
    QT_PREFIX=";$WORK/build/qt/arm64-osx-dynamic"
    export Qt6_DIR="$WORK/build/qt/arm64-osx-dynamic/share/Qt6"
fi
MPV_PREFIX="$WORK/prefix/mpv$MPV_SUFFIX"
# GLFW's libEGL (ports/glfw3): by rpath in the product, so the app finds its own copy
if [ "${PRODUCT:-0}" = 1 ]; then EGL_LIB="@rpath/libEGL.1.dylib"; else EGL_LIB="$WORK/prefix/mesa/lib/libEGL.1.dylib"; fi
BREW=/opt/homebrew
export PATH="$BREW/bin:$PATH"
mkdir -p "$WORK"/{src,build,prefix,logs,data}
TIMES="$WORK/logs/build-times.txt"

ASSET_BLOCK=""
if [ "${MIRROR:-0}" = 1 ]; then
    [ -d "$MIRROR_DIR" ] || { echo "MIRROR=1: no mirror folder $MIRROR_DIR" >&2; exit 1; }
    for v in $(compgen -v MIRROR_ | grep -vx 'MIRROR_DIR\|MIRROR_HOSTS'); do
        [ -d "$MIRROR_DIR/${!v}" ] || { echo "MIRROR=1: $v: no mirror $MIRROR_DIR/${!v}" >&2; exit 1; }
    done
    n=0
    for h in $MIRROR_HOSTS; do
        export "GIT_CONFIG_KEY_$n=url.$MIRROR_DIR/$h/.insteadOf" "GIT_CONFIG_VALUE_$n=https://$h/"
        n=$((n + 1))
    done
    # submodules from local repositories (libplacebo's)
    export "GIT_CONFIG_KEY_$n=protocol.file.allow" "GIT_CONFIG_VALUE_$n=always"
    export GIT_CONFIG_COUNT=$((n + 1)) GIT_ALLOW_PROTOCOL=file
    ASSET_BLOCK=";x-block-origin"
fi

stamp() { echo "$(date '+%F %T') $*" | tee -a "$TIMES"; }
timed() {  # timed <label> <command...>
    local label=$1; shift; local t0=$SECONDS
    stamp "start $label"
    "$@"
    stamp "done  $label in $((SECONDS - t0)) s"
}

check_prereqs() {
    local missing=()
    for t in /usr/bin/clang /usr/bin/flex "$BREW/bin/meson" "$BREW/bin/ninja" "$BREW/bin/cmake" \
             "$BREW/opt/llvm/bin/llvm-config" "$BREW/opt/bison/bin/bison" \
             "$BREW/opt/vulkan-loader/lib/libvulkan.1.dylib" "$BREW/bin/python3" /usr/bin/git; do
        [ -e "$t" ] || missing+=("$t")
    done
    if [ ${#missing[@]} -gt 0 ]; then
        echo "Missing build prerequisites:" >&2; printf '  %s\n' "${missing[@]}" >&2
        echo "Homebrew: brew install meson ninja cmake llvm bison vulkan-loader python" >&2
        exit 1
    fi
}

# clone_pinned <dir> <url> <sha>: shallow fetch of exactly one commit
clone_pinned() {
    local dir=$1 url=$2 sha=$3
    if [ -d "$dir/.git" ]; then
        echo "  $dir exists at $(git -C "$dir" rev-parse --short HEAD); leaving it"; return
    fi
    git init -q "$dir"
    git -C "$dir" remote add origin "$url"
    git -C "$dir" fetch -q --depth 1 origin "$sha"
    git -C "$dir" -c advice.detachedHead=false checkout -q FETCH_HEAD
    git -C "$dir" tag osmac-pin
}

# apply_series <dir> <patch dir>: git am (mail-format) or git apply + commit (plain diff)
apply_series() {
    local dir=$1 pdir=$2 p
    for p in "$pdir"/*.patch; do
        [ -e "$p" ] || continue
        if head -1 "$p" | grep -q '^From [0-9a-f]\{40\} '; then
            git -C "$dir" -c user.name=osmac -c user.email=osmac@localhost am -q --keep-cr "$p"
        else
            git -C "$dir" apply "$p"
            git -C "$dir" add -A
            git -C "$dir" -c user.name=osmac -c user.email=osmac@localhost commit -q -m "osmac: $(basename "$p")"
        fi
        echo "  applied $(basename "$p")"
    done
}

stage_fetch() {
    cd "$WORK/src"
    if [ ! -d mesa/.git ]; then clone_pinned mesa "$MESA_URL" "$MESA_REF"; apply_series mesa "$REPO/patches/mesa"
        [ "${DEV:-0}" = 1 ] && apply_series mesa "$REPO/patches/dev/mesa"; fi
    if [ ! -d glfw/.git ]; then clone_pinned glfw "$GLFW_URL" "$GLFW_REF"; apply_series glfw "$REPO/patches/glfw"; fi
    if [ ! -d "$OS_TREE/.git" ]; then
        clone_pinned "$OS_TREE" "$OPENSPACE_URL" "$OPENSPACE_REF"
        apply_series "$OS_TREE" "$REPO/patches/openspace"
        [ "${DEV:-0}" = 1 ] && apply_series "$OS_TREE" "$REPO/patches/dev/os"
    fi
    if [ ! -d vcpkg/.git ]; then
        # Full history (blob-less): manifests name a vcpkg baseline commit by hash.
        git clone -q --filter=blob:none "$VCPKG_URL" vcpkg
        git -C vcpkg -c advice.detachedHead=false checkout -q "$VCPKG_REF"
        git -C vcpkg tag osmac-pin
        if [ "${MIRROR:-0}" = 1 ]; then
            # The vcpkg tool from the mirror, checked against the hash vcpkg pins for it
            # (bootstrap-vcpkg.sh would download it from GitHub's releases)
            # shellcheck disable=SC1091
            ( source vcpkg/scripts/vcpkg-tool-metadata.txt
              f="$MIRROR_DIR/$MIRROR_FILES/vcpkg-macos-$VCPKG_TOOL_RELEASE_TAG"
              [ "$(shasum -a 512 "$f" | cut -d' ' -f1)" = "$VCPKG_MACOS_SHA" ] ||
                  { echo "MIRROR=1: $f missing or its hash differs" >&2; exit 1; }
              cp "$f" vcpkg/vcpkg && chmod +x vcpkg/vcpkg )
        else
            (cd vcpkg && ./bootstrap-vcpkg.sh -disableMetrics)
        fi
    fi
    # vcpkg overlay ports, with the work tree's absolute paths filled in
    rm -rf "$VCPKG_OVERLAY"; mkdir -p "$VCPKG_OVERLAY"
    cp -R "$REPO/ports/glfw3" "$REPO/ports/sgct" "$REPO/ports/kubazip" "$REPO/ports/erfa" "$VCPKG_OVERLAY/"
    sed -i '' "s|@WORK@|$WORK|g; s|@EGL_LIB@|$EGL_LIB|g" "$VCPKG_OVERLAY/glfw3/portfile.cmake"
    sed -i '' "s|@WORK@|$WORK|g" "$VCPKG_OVERLAY/sgct/portfile.cmake"
    cp "$REPO/patches/sgct/"*.patch "$VCPKG_OVERLAY/sgct/"
    # HANDOFF="syphon ndi" (either or both) builds SGCT with those outputs (P3), by making
    # them default features of the overlay port. Off unless asked for. Syphon needs
    # scripts/p3a/build-syphon.sh first; NDI needs the SDK expanded into work/ndi-sdk.
    if [ -n "${HANDOFF:-}" ]; then
        "$BREW/bin/python3" - "$VCPKG_OVERLAY/sgct/vcpkg.json" $HANDOFF <<'PY'
import json, sys
p = sys.argv[1]
m = json.load(open(p))
for f in sys.argv[2:]:
    assert f in m["features"], f"unknown SGCT feature {f}"
m["default-features"] = sys.argv[2:]
json.dump(m, open(p, "w"), indent=2)
PY
    fi
    fetch_assets
}

# vcpkg asset cache (vcpkg-assets.txt): each file stored under its SHA-512, as vcpkg's
# x-azurl source expects; tried URL by URL, kept only if the hash matches.
ASSETS="$WORK/build/vcpkg-assets"
fetch_assets() {
    mkdir -p "$ASSETS"
    # MIRROR=1: the whole asset cache of the mirror (every port's source archive; APFS
    # clones), since vcpkg may not download (x-block-origin)
    if [ "${MIRROR:-0}" = 1 ]; then
        local a
        for a in "$MIRROR_DIR/$MIRROR_VCPKG_ASSETS"/*; do
            [ -f "$ASSETS/$(basename "$a")" ] || cp -c "$a" "$ASSETS/"
        done
    fi
    local sha name urls u tmp
    while read -r sha name urls; do
        case "$sha" in ''|\#*) continue ;; esac
        [ -f "$ASSETS/$sha" ] && continue
        if [ "${MIRROR:-0}" = 1 ]; then
            [ -f "$MIRROR_DIR/vcpkg-assets/$sha" ] || { echo "asset $name: not in $MIRROR_DIR/vcpkg-assets" >&2; exit 1; }
            cp -c "$MIRROR_DIR/vcpkg-assets/$sha" "$ASSETS/$sha"; echo "  asset $name from the mirror"; continue
        fi
        tmp="$ASSETS/.part-$name"
        for u in $urls; do
            if curl -fsSL --retry 2 --max-time 300 -o "$tmp" "$u" &&
               [ "$(shasum -a 512 "$tmp" | cut -d' ' -f1)" = "$sha" ]; then
                mv "$tmp" "$ASSETS/$sha"; echo "  asset $name from $u"; break
            fi
            echo "  asset $name: $u failed or hash differs; trying next"
        done
        rm -f "$tmp"
        [ -f "$ASSETS/$sha" ] || { echo "asset $name: no URL worked" >&2; exit 1; }
    done < "$REPO/vcpkg-assets.txt"
}

stage_mesa() {
    # Two-stage build after athei/mach9 bin/build-mesa.sh 670549ff (see the spike's S0/S1 reports).
    local SRC="$WORK/src/mesa" B="$WORK/build/mesa" PREFIX="$WORK/prefix/mesa"
    local VENV="$B/venv" TOOLS_BUILD="$B/tools" DRIVER_BUILD="$B/driver"
    local TOOLS="src/compiler/clc/mesa_clc src/compiler/spirv/vtn_bindgen2 src/kosmickrisp/clc/kk_clc"
    mkdir -p "$B"
    (
    unset CC CXX OBJC OBJCXX CFLAGS CXXFLAGS OBJCFLAGS CPPFLAGS LDFLAGS PKG_CONFIG_PATH PKG_CONFIG_LIBDIR
    if [ ! -x "$VENV/bin/python3" ]; then
        "$BREW/bin/python3" -m venv "$VENV"
        # shellcheck disable=SC2086
        "$VENV/bin/python3" -m pip install --quiet --disable-pip-version-check $MESA_PY_REQS
    fi
    export PATH="$VENV/bin:$PATH"
    cat > "$B/tools-native.ini" <<EOF
[binaries]
c = '/usr/bin/clang'
cpp = '/usr/bin/clang++'
objc = '/usr/bin/clang'
objcpp = '/usr/bin/clang++'
llvm-config = '$BREW/opt/llvm/bin/llvm-config'
EOF
    (
        export PKG_CONFIG_PATH="$BREW/lib/pkgconfig"
        [ -f "$TOOLS_BUILD/build.ninja" ] || "$BREW/bin/meson" setup "$TOOLS_BUILD" "$SRC" \
            --native-file "$B/tools-native.ini" --buildtype=release \
            -Dplatforms=macos -Dvulkan-drivers=kosmickrisp -Dgallium-drivers= \
            -Dopengl=false -Dzstd=disabled -Dmesa-clc=enabled -Dprecomp-compiler=enabled
        # shellcheck disable=SC2086
        "$BREW/bin/ninja" -C "$TOOLS_BUILD" $TOOLS
    )
    local min="-mmacosx-version-min=$MACOS_FLOOR"
    cat > "$B/driver-native.ini" <<EOF
[binaries]
c = '/usr/bin/clang'
cpp = '/usr/bin/clang++'
objc = '/usr/bin/clang'
objcpp = '/usr/bin/clang++'
mesa_clc = '$TOOLS_BUILD/src/compiler/clc/mesa_clc'
vtn_bindgen2 = '$TOOLS_BUILD/src/compiler/spirv/vtn_bindgen2'
kk_clc = '$TOOLS_BUILD/src/kosmickrisp/clc/kk_clc'
bison = '$BREW/opt/bison/bin/bison'
flex = '/usr/bin/flex'
cmake = 'false'
[built-in options]
c_args = ['$min']
cpp_args = ['$min']
objc_args = ['$min']
c_link_args = ['$min', '-framework', 'CoreGraphics']
cpp_link_args = ['$min', '-framework', 'CoreGraphics']
objc_link_args = ['$min', '-framework', 'CoreGraphics']
EOF
    export MACOSX_DEPLOYMENT_TARGET=$MACOS_FLOOR PKG_CONFIG_LIBDIR= NINJA="$BREW/bin/ninja"
    export PATH="$VENV/bin:/usr/bin:/bin:/usr/sbin:/sbin"
    [ -f "$DRIVER_BUILD/build.ninja" ] || "$BREW/bin/meson" setup "$DRIVER_BUILD" "$SRC" \
        --native-file "$B/driver-native.ini" --prefix="$PREFIX" --buildtype=release \
        -Dplatforms=macos -Dvulkan-drivers=kosmickrisp -Dgallium-drivers=zink \
        -Dopengl=true -Degl=enabled -Dgles1=disabled -Dgles2=disabled \
        -Dglx=disabled -Dgbm=disabled -Ddraw-use-llvm=false \
        -Dvulkan-loader-rpath="$BREW/opt/vulkan-loader/lib" \
        -Dmesa-clc=system -Dprecomp-compiler=system \
        -Dllvm=disabled -Dspirv-tools=disabled \
        -Dzstd=disabled -Ddisplay-info=disabled -Dexpat=disabled \
        -Dxmlconfig=disabled -Dvalgrind=disabled -Dlibunwind=disabled \
        -Dlmsensors=disabled -Dglvnd=disabled -Dgallium-va=disabled
    "$BREW/bin/ninja" -C "$DRIVER_BUILD"
    "$BREW/bin/ninja" -C "$DRIVER_BUILD" install
    )
    echo "  Mesa installed into $PREFIX"
}

# The Vulkan loader the app bundle ships (P6 step 5): pinned, built for MACOS_FLOOR into
# $WORK/prefix/vulkan-loader, so the bundle never depends on what Homebrew updates. Mesa's
# build still uses Homebrew's loader to compile against; the bundle loads this one.
stage_vkloader() {
    local B="$WORK/build/vulkan" PREFIX="$WORK/prefix/vulkan-loader"
    mkdir -p "$B"
    cd "$WORK/src"
    [ -d Vulkan-Headers/.git ] || clone_pinned Vulkan-Headers "$VULKAN_HEADERS_URL" "$VULKAN_HEADERS_REF"
    [ -d Vulkan-Loader/.git ] || clone_pinned Vulkan-Loader "$VULKAN_LOADER_URL" "$VULKAN_LOADER_REF"
    export MACOSX_DEPLOYMENT_TARGET=$MACOS_FLOOR
    "$BREW/bin/cmake" -S Vulkan-Headers -B "$B/headers" -G Ninja -DCMAKE_MAKE_PROGRAM="$BREW/bin/ninja" \
        -DCMAKE_INSTALL_PREFIX="$PREFIX"
    "$BREW/bin/cmake" --install "$B/headers"
    "$BREW/bin/cmake" -S Vulkan-Loader -B "$B/loader" -G Ninja -DCMAKE_MAKE_PROGRAM="$BREW/bin/ninja" \
        -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$PREFIX" \
        -DCMAKE_C_COMPILER=/usr/bin/clang -DCMAKE_CXX_COMPILER=/usr/bin/clang++ \
        -DCMAKE_OSX_DEPLOYMENT_TARGET="$MACOS_FLOOR" -DCMAKE_OSX_ARCHITECTURES=arm64 \
        -DVULKAN_HEADERS_INSTALL_DIR="$PREFIX" -DBUILD_TESTS=OFF -DUPDATE_DEPS=OFF
    "$BREW/bin/ninja" -C "$B/loader"
    "$BREW/bin/cmake" --install "$B/loader"
    echo "  Vulkan loader installed into $PREFIX"
}

# libmpv for the video module: ffmpeg and libass from vcpkg (deps/mpv/vcpkg.json, LGPL
# features only), libplacebo and mpv from pinned clones, built with meson into
# $WORK/prefix/mpv. mpv is built as libmpv only (no player), LGPL (-Dgpl=false), without
# Lua (OpenSpace has its own), Vulkan, Swift or Cocoa: OpenGL through the render API only
# (plain-gl), on the context OpenSpace hands it.
stage_mpv() {
    # PRODUCT=1: its own copy (build/mpv-product, prefix/mpv-product) with ffmpeg and the
    # rest from the floor triplet; the developer build's libmpv carries 27.0 objects
    local B="$WORK/build/mpv$MPV_SUFFIX" PREFIX="$MPV_PREFIX" DEPS="$WORK/build/mpv-deps$MPV_SUFFIX"
    mkdir -p "$B" "$PREFIX"
    export VCPKG_ROOT="$WORK/src/vcpkg" VCPKG_DISABLE_METRICS=1
    export VCPKG_DEFAULT_BINARY_CACHE="$WORK/build/vcpkg-bincache"
    export X_VCPKG_ASSET_SOURCES="x-azurl,file://$ASSETS,,readwrite$ASSET_BLOCK"
    mkdir -p "$VCPKG_DEFAULT_BINARY_CACHE"  # this stage runs before stage_openspace makes it
    "$VCPKG_ROOT/vcpkg" install --triplet="$VCPKG_TRIPLET" --overlay-triplets="$REPO/triplets" \
        --x-manifest-root="$REPO/deps/mpv" --x-install-root="$DEPS" \
        --overlay-ports="$WORK/src/$OS_TREE/support/vcpkg/ports" \
        ${MPV_VCPKG_OPTS:-}
    # LGPL only (Dave, 13 Nov): stop if ffmpeg's configure reported anything else. On a
    # binary-cache hit there is no buildtree; the manifest's features decide it then.
    local flog="$VCPKG_ROOT/buildtrees/ffmpeg/build-$VCPKG_TRIPLET-rel-out.log"
    if [ -f "$flog" ]; then
        grep '^License:' "$flog" | tee "$WORK/logs/ffmpeg-license.txt"
        grep -q '^License: LGPL' "$flog" || { echo "ffmpeg is not LGPL; stopping" >&2; exit 1; }
    fi
    cd "$WORK/src"
    if [ ! -d libplacebo/.git ]; then
        clone_pinned libplacebo "$LIBPLACEBO_URL" "$LIBPLACEBO_REF"
        git -C libplacebo submodule update --init --depth 1
        apply_series libplacebo "$REPO/patches/libplacebo"
    fi
    if [ ! -d mpv/.git ]; then
        clone_pinned mpv "$MPV_URL" "$MPV_REF"
        apply_series mpv "$REPO/patches/mpv"
    fi
    export PKG_CONFIG_LIBDIR="$PREFIX/lib/pkgconfig:$DEPS/$VCPKG_TRIPLET/lib/pkgconfig"
    export MACOSX_DEPLOYMENT_TARGET=$MACOS_FLOOR
    local min="-mmacosx-version-min=$MACOS_FLOOR"
    [ -f "$B/libplacebo/build.ninja" ] || "$BREW/bin/meson" setup "$B/libplacebo" "$WORK/src/libplacebo" \
        --prefix="$PREFIX" --buildtype=release --default-library=static \
        -Dc_args="$min" -Dcpp_args="$min" \
        -Dvulkan=disabled -Dopengl=enabled -Dgl-proc-addr=disabled -Dd3d11=disabled -Dglslang=disabled \
        -Dshaderc=disabled -Dlcms=disabled -Ddovi=disabled -Dlibdovi=disabled \
        -Dunwind=disabled -Dxxhash=disabled -Ddemos=false -Dtests=false -Dbench=false
    "$BREW/bin/ninja" -C "$B/libplacebo" install
    [ -f "$B/mpv/build.ninja" ] || "$BREW/bin/meson" setup "$B/mpv" "$WORK/src/mpv" \
        --prefix="$PREFIX" --buildtype=release --default-library=shared --prefer-static \
        -Dc_args="$min" -Dc_link_args="$min" -Dobjc_args="$min" \
        -Dlibmpv=true -Dcplayer=false -Dgpl=false -Dtests=false \
        -Dlua=disabled -Djavascript=disabled -Dvulkan=disabled -Dshaderc=disabled \
        -Dswift-build=disabled -Dcocoa=disabled -Dmacos-cocoa-cb=disabled \
        -Dgl-cocoa=disabled -Degl=disabled -Dplain-gl=enabled -Dgl=enabled \
        -Dvideotoolbox-gl=disabled -Dvideotoolbox-pl=disabled \
        -Dmacos-media-player=disabled -Dmacos-touchbar=disabled \
        -Dmanpage-build=disabled -Dhtml-build=disabled -Dpdf-build=disabled
    "$BREW/bin/ninja" -C "$B/mpv" install
    echo "  libmpv installed into $PREFIX"
}

stage_openspace() {
    local SRC="$WORK/src/$OS_TREE" BDIR="$WORK/build/$BUILD_NAME"
    export VCPKG_ROOT="$WORK/src/vcpkg" VCPKG_DISABLE_METRICS=1
    # A private binary cache, so a clean work tree really builds every port.
    export VCPKG_DEFAULT_BINARY_CACHE="$WORK/build/vcpkg-bincache"
    # Downloads: the asset cache first, then the port's own URL. readwrite also keeps every
    # other download there, so a later rebuild needs no network for sources.
    export X_VCPKG_ASSET_SOURCES="x-azurl,file://$ASSETS,,readwrite$ASSET_BLOCK"
    mkdir -p "$VCPKG_DEFAULT_BINARY_CACHE"
    local OFF="CEFWEBGUI MOLECULE KAMELEON KAMELEONVOLUME SPOUT TOUCH OPENSOUNDCONTROL SOLARBROWSING ISWA MULTIRESVOLUME TELEMETRY FIELDLINES FIELDLINESSEQUENCE"
    local args=() m
    # Modules turned on by the port so far, set explicitly so that a build folder made with
    # an older OFF list (CMake keeps cached values) turns them on too. GAUSSIANSPLATTING: P7g step 2
    local ON="WEBGUI AUDIO FITSFILEREADER GAIA VIDEO WEBBROWSER SKYBROWSER GAUSSIANSPLATTING"
    # EXTRA_ON: modules to turn on for a trial build only (P7d step 6: CEFWEBGUI); never the product's
    for m in ${EXTRA_ON:-}; do OFF=" $OFF "; OFF="${OFF/ $m / }"; ON="$ON $m"; done
    for m in $OFF; do args+=("-DOPENSPACE_MODULE_${m}=OFF"); done
    for m in $ON; do args+=("-DOPENSPACE_MODULE_${m}=ON"); done
    [ -n "${HIGH_DEBUG:-}" ] && args+=("-DOPENSPACE_HIGH_DEBUG_MODE=$HIGH_DEBUG")
    # The product targets the macOS floor (P6); the developer build keeps the SDK's default
    if [ "${PRODUCT:-0}" = 1 ]; then
        export MACOSX_DEPLOYMENT_TARGET=$MACOS_FLOOR
        args+=("-DCMAKE_OSX_DEPLOYMENT_TARGET=$MACOS_FLOOR")
        # vcpkg's build trees reach 16 GB for a full rebuild; keep only the binary cache
        args+=("-DVCPKG_INSTALL_OPTIONS=--clean-after-build")
        # libEGL by rpath (above): the work tree's Mesa while the binary runs from the
        # tree; packaging/make-bundle.sh replaces this rpath with the bundle's Frameworks
        args+=("-DCMAKE_BUILD_RPATH=$WORK/prefix/mesa/lib")
        # No static Qt anywhere (LGPL): vcpkg's "qt" feature off; the launcher (LAUNCHER=1)
        # uses the dynamic Qt frameworks of scripts/p5b/build-qt.sh
        args+=("-DOPENSPACE_USE_SYSTEM_QT=ON")
    fi
    # WebGui's Node.js from the asset cache (vcpkg-assets.txt), so no download at configure
    local node_sha; node_sha=$(awk '$2 ~ /^node-v.*-darwin-arm64.tar.gz$/ {print $1}' "$REPO/vcpkg-assets.txt")
    [ -n "$node_sha" ] && args+=("-DOPENSPACE_NODEJS_ARCHIVE=$ASSETS/$node_sha")
    # MIRROR=1: CEF's binary distribution from the mirror, where OpenSpace's configure looks
    # before it downloads one (modules/webbrowser/cmake/cef_support.cmake)
    if [ "${MIRROR:-0}" = 1 ]; then
        local cefdir="$BDIR/modules/webbrowser/ext/cef" f
        mkdir -p "$cefdir"
        for f in "$MIRROR_DIR/$MIRROR_FILES"/cef_binary_*; do
            [ -f "$cefdir/$(basename "$f")" ] || cp -c "$f" "$cefdir/"
        done
    fi
    "$BREW/bin/cmake" -S "$SRC" -B "$BDIR" -G Ninja -DCMAKE_MAKE_PROGRAM="$BREW/bin/ninja" \
        -DCMAKE_BUILD_TYPE="$BUILD_TYPE" \
        -DCMAKE_C_COMPILER=/usr/bin/clang -DCMAKE_CXX_COMPILER=/usr/bin/clang++ \
        -DCMAKE_TOOLCHAIN_FILE="$VCPKG_ROOT/scripts/buildsystems/vcpkg.cmake" \
        -DVCPKG_TARGET_TRIPLET="$VCPKG_TRIPLET" -DVCPKG_OVERLAY_TRIPLETS="$REPO/triplets" \
        -DVCPKG_OVERLAY_PORTS="$VCPKG_OVERLAY" \
        -DVCPKG_INSTALLED_DIR="$VCPKG_INSTALLED" \
        -DOPENSPACE_HAVE_TESTS=OFF \
        -DOPENSPACE_APPLICATION_OPENSPACE-LAUNCHER="$LAUNCHER_ONOFF" \
        -DOPENSPACE_APPLICATION_SYNC=OFF -DOPENSPACE_APPLICATION_TASKRUNNER=OFF \
        -DOPENSPACE_APPLICATION_ASSETBUILDER=OFF -DOPENSPACE_APPLICATION_DOCSWRITER=OFF \
        -DOPENSPACE_MODULE_VOLUME=ON -DOPENSPACE_MODULE_SPACECRAFTINSTRUMENTS=ON \
        -DOPENSPACE_MACOS_VK_DRIVER_FILES="$WORK/prefix/mesa/share/vulkan/icd.d" \
        -DCMAKE_PREFIX_PATH="$MPV_PREFIX$QT_PREFIX" \
        "${args[@]}"
    # Every build folder writes the same $SRC/bin/OpenSpace; remove it so that switching
    # between build folders always relinks, and record which folder made it.
    rm -f "$SRC/bin/OpenSpace"
    "$BREW/bin/ninja" -C "$BDIR"
    echo "$BUILD_NAME $BUILD_TYPE HIGH_DEBUG=${HIGH_DEBUG:-default}" > "$SRC/bin/OpenSpace.build"
    write_cfg_override
}

# The regression kit: Python venv (numpy, Pillow, openspace-api pinned) and the window logger
stage_tools() {
    "$BREW/bin/python3" -m venv "$WORK/py-venv"
    "$WORK/py-venv/bin/pip" install -q -r "$REPO/tools/requirements.txt"
    swiftc -O "$REPO/tools/winstate/winstate.swift" -o "$WORK/winstate"
}

# Data for every work tree lives in ONE fixed folder, $OSMAC_DATA (default
# ~/openspace-mac-port/data, git-ignored). Globebrowsing names its tile-cache folders after
# a hash of each dataset's absolute path inside the sync folder, so sync must sit at the
# same path for every tree or each tree builds (and freezes) its own tiles (REPORT-P0 §3.4).
#   sync/              OpenSpace sync folder
#   mrf-cache/         live tile cache, for ordinary use
#   mrf-cache-frozen/  the reference cache: filled by scripts/warm-cache.sh, then only ever
#                      cloned per measured run (scripts/session.sh), never written
DATA="${OSMAC_DATA:-$HOME/openspace-mac-port/data}"
stage_config() { write_cfg_override; }
write_cfg_override() {
    mkdir -p "$DATA"
    if [ ! -d "$DATA/sync" ]; then
        if [ -n "${SEED_SYNC:-}" ]; then cp -cR "$SEED_SYNC" "$DATA/sync"; else mkdir -p "$DATA/sync"; fi
    fi
    mkdir -p "$DATA/mrf-cache"
    cat > "$WORK/src/$OS_TREE/openspace.cfg.override" <<CFG
-- Written by scripts/build-all.sh; local to this work tree. Data: $DATA (shared by trees).
-- session.sh points OSMAC_SYNC at a per-run sync folder (frozen satellite files, P2a step 6)
Paths.SYNC = os.getenv([[OSMAC_SYNC]]) or [[$DATA/sync]]
ModuleConfigurations.GlobeBrowsing.MRFCacheEnabled = true
-- session.sh points OSMAC_MRF_CACHE at a fresh clone of the frozen reference cache
ModuleConfigurations.GlobeBrowsing.MRFCacheLocation = os.getenv([[OSMAC_MRF_CACHE]]) or [[$DATA/mrf-cache]]
VersionCheckUrl = [[]]
-- As in the spike: OpenSpace's GL debug callback on unless OSMAC_GL_DEBUG=0. The context
-- only carries the debug flag with SPIKE_GL_DEBUG_CONTEXT=1 (dev patch).
OpenGLDebugContext.Activate = (os.getenv([[OSMAC_GL_DEBUG]]) ~= [[0]])
-- OSMAC_CEF_DEBUG=1: Chromium's remote debugging for the embedded browser (localhost:8088)
ModuleConfigurations.WebBrowser.EnableRemoteDebugging = (os.getenv([[OSMAC_CEF_DEBUG]]) == [[1]])
CFG
}

check_prereqs
stages=("$@"); [ ${#stages[@]} -eq 0 ] && stages=(fetch mesa vkloader mpv openspace tools)
stamp "build-all: WORK=$WORK BUILD_TYPE=$BUILD_TYPE DEV=${DEV:-0} PRODUCT=${PRODUCT:-0} OS_TREE=$OS_TREE BUILD_NAME=$BUILD_NAME HANDOFF=${HANDOFF:-} TRIPLET=$VCPKG_TRIPLET stages=${stages[*]} repo=$(git -C "$REPO" rev-parse --short HEAD 2>/dev/null || echo uncommitted)"
for s in "${stages[@]}"; do timed "$s" "stage_$s"; done
stamp "build-all: finished"
