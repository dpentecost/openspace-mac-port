# vcpkg triplet for the shared product build (P6): as vcpkg's arm64-osx, but built for the
# port's macOS floor (pins.env MACOS_FLOOR; scripts/build-all.sh checks the two agree).
# Without it vcpkg's static libraries target the SDK's version (27.0), above the floor.
set(VCPKG_TARGET_ARCHITECTURE arm64)
set(VCPKG_CRT_LINKAGE dynamic)
set(VCPKG_LIBRARY_LINKAGE static)

set(VCPKG_CMAKE_SYSTEM_NAME Darwin)
set(VCPKG_OSX_ARCHITECTURES arm64)
# Qt's ports pick their own (lower) target and refuse one above 14.0 (QCocoaScreen), as in the
# developer build; every other port targets the floor.
if(NOT PORT MATCHES "^qt")
    set(VCPKG_OSX_DEPLOYMENT_TARGET 26.4)
endif()
