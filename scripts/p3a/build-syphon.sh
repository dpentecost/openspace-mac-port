#!/bin/bash
# Build Syphon.framework from the pinned source (pins.env SYPHON_REF) with clang, without
# Xcode (P3a ruling on the readback stop). Only the parts a CPU-side server and client
# need: the server and client bases, their connection managers, messaging and the server
# directory. The OpenGL and Metal servers and clients, and the Metal shaders, are left out:
# this Mini has no Xcode and so no Metal compiler, and Mesa's OpenGL is not Apple's.
# Output: work/prefix/syphon/Syphon.framework (install name @rpath/Syphon.framework/...).
set -euo pipefail
REPO="$(cd "$(dirname "$0")/../.." && pwd)"
WORK="$REPO/work"
SRC="$WORK/src/syphon"
OUT="$WORK/prefix/syphon"
OBJ="$WORK/build/syphon"
source "$REPO/pins.env"

git -C "$SRC" rev-parse HEAD | grep -qx "$SYPHON_REF" || {
    echo "work/src/syphon is not at SYPHON_REF $SYPHON_REF"; exit 1; }

SOURCES=(
    SyphonServerBase.m SyphonServerConnectionManager.m
    SyphonClientBase.m SyphonClientConnectionManager.m
    SyphonServerDirectory.m SyphonPrivate.m
    SyphonMessaging.m SyphonMessageSender.m SyphonMessageReceiver.m
    SyphonCFMessageSender.m SyphonCFMessageReceiver.m SyphonMessageQueue.m
    SyphonDispatch.c
)
# The public headers of what is built: the bases, subclassing and the directory
HEADERS=(SyphonServerBase.h SyphonClientBase.h SyphonSubclassing.h SyphonServerDirectory.h)

rm -rf "$OBJ" "$OUT/Syphon.framework"
mkdir -p "$OBJ/include/Syphon" "$OUT"
for h in "${HEADERS[@]}"; do cp "$SRC/$h" "$OBJ/include/Syphon/"; done

FW="$OUT/Syphon.framework/Versions/A"
mkdir -p "$FW/Headers" "$FW/Resources"
CFLAGS=(-arch arm64 -mmacosx-version-min=13.0 -O2 -g -fvisibility=default
        -include "$SRC/Syphon_Prefix.pch" -I"$OBJ/include" -I"$SRC")
objs=()
for s in "${SOURCES[@]}"; do
    o="$OBJ/${s%.*}.o"
    if [[ $s == *.m ]]; then
        /usr/bin/clang -x objective-c -fobjc-arc "${CFLAGS[@]}" -c "$SRC/$s" -o "$o"
    else
        /usr/bin/clang -x c -fblocks -arch arm64 -mmacosx-version-min=13.0 -O2 -g \
            -I"$SRC" -c "$SRC/$s" -o "$o"
    fi
    objs+=("$o")
done
/usr/bin/clang -dynamiclib -arch arm64 -mmacosx-version-min=13.0 -fobjc-arc \
    -install_name @rpath/Syphon.framework/Versions/A/Syphon \
    -current_version 1 -compatibility_version 1 \
    -framework Foundation -framework Cocoa -framework IOSurface -framework CoreVideo \
    "${objs[@]}" -o "$FW/Syphon"
for h in "${HEADERS[@]}"; do cp "$SRC/$h" "$FW/Headers/"; done
cp "$SRC/License.txt" "$FW/Resources/"
sed -e 's/${EXECUTABLE_NAME}/Syphon/; s/${PRODUCT_BUNDLE_IDENTIFIER}/info.v002.Syphon/' \
    -e 's/${PRODUCT_NAME}/Syphon/; s/$(PRODUCT_BUNDLE_PACKAGE_TYPE)/FMWK/' \
    "$SRC/Info.plist" > "$FW/Resources/Info.plist"
ln -sfn A "$OUT/Syphon.framework/Versions/Current"
ln -sfn Versions/Current/Syphon "$OUT/Syphon.framework/Syphon"
ln -sfn Versions/Current/Headers "$OUT/Syphon.framework/Headers"
ln -sfn Versions/Current/Resources "$OUT/Syphon.framework/Resources"
echo "Syphon $SYPHON_REF -> $OUT/Syphon.framework"
nm -gU "$FW/Syphon" | grep -c 'OBJC_CLASS_\$_Syphon' | xargs echo "classes exported:"
