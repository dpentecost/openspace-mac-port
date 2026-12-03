vcpkg_from_github(
    OUT_SOURCE_PATH SOURCE_PATH
    REPO kuba--/zip
    REF "v${VERSION}"
    # OpenSpace macOS port (P6, 1 Dec 2026): GitHub now serves a different archive for tag
    # v0.3.15 (commit 5f68005), hash f445120d... instead of vcpkg's 817da7dd... The original
    # was never kept here (the developer build took kubazip from the binary cache). The new
    # archive's src/zip.h is identical to the one the developer build installed.
    # Checked (P6a review A3, 2 Dec): the tag v0.3.15 is an annotated tag made 2026-08-01,
    # pointing at commit 5f68005 (2026-08-01), four weeks before vcpkg pinned 0.3.15
    # (abb6dda5c, 2026-08-30), and not re-made since; a fresh clone of the tag and this
    # archive's tree are identical (diff -r, .git excluded). A packaging change only.
    SHA512 f445120d03c9d21b91784a12fd2ae33357a7d116270158ff8e5a88eade586a534d69c50de059d4a9399610720b2076a39117721ca6cd16bade60c676197f2e9c
    HEAD_REF master
    PATCHES
        fix-name-conflict.diff
        disable-werror.patch
        fix-project-version.patch # https://github.com/kuba--/zip/commit/dd80aeab4293d1e11e31af20fabfd538d88625ef
)

vcpkg_cmake_configure(
    SOURCE_PATH "${SOURCE_PATH}"
    OPTIONS
        -DCMAKE_DISABLE_TESTING=ON
)

vcpkg_cmake_install()
vcpkg_cmake_config_fixup(CONFIG_PATH "lib/cmake/zip" PACKAGE_NAME "zip-kuba--")

if(VCPKG_LIBRARY_LINKAGE STREQUAL "dynamic")
    vcpkg_replace_string("${CURRENT_PACKAGES_DIR}/include/kubazip/zip/zip.h" "#ifndef ZIP_SHARED" "#if 0")
endif()

file(REMOVE_RECURSE "${CURRENT_PACKAGES_DIR}/debug/include")

# legacy polyfill
file(INSTALL "${CURRENT_PORT_DIR}/kubazipConfig.cmake" "${CURRENT_PORT_DIR}/usage" DESTINATION "${CURRENT_PACKAGES_DIR}/share/${PORT}")

vcpkg_install_copyright(
    FILE_LIST
        "${SOURCE_PATH}/LICENSE.txt"
        "${SOURCE_PATH}/src/miniz.h"
)
