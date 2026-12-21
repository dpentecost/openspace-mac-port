# OpenSpace Mac port (P8): ERFA has no port in our vcpkg ("iausofa" is the same code under SOFA's
# own licence). The release's C sources, built as one static library by the CMakeLists.txt beside
# this file (ERFA ships autotools and meson files only).
vcpkg_from_github(
    OUT_SOURCE_PATH SOURCE_PATH
    REPO liberfa/erfa
    REF "v${VERSION}"
    SHA512 c05fc4a769172b60fe39cbd96294974577279724513cc91af9f1134b3a8f34ab201beab91fc4e0c06d89e5493f930dd8fe0a3f9adcd02c115922cd0447f8f1ce
    HEAD_REF master
)
file(COPY "${CMAKE_CURRENT_LIST_DIR}/CMakeLists.txt" DESTINATION "${SOURCE_PATH}")

vcpkg_check_linkage(ONLY_STATIC_LIBRARY)
vcpkg_cmake_configure(SOURCE_PATH "${SOURCE_PATH}")
vcpkg_cmake_install()
vcpkg_cmake_config_fixup(PACKAGE_NAME unofficial-erfa CONFIG_PATH share/unofficial-erfa)

file(REMOVE_RECURSE "${CURRENT_PACKAGES_DIR}/debug/include" "${CURRENT_PACKAGES_DIR}/debug/share")
vcpkg_install_copyright(FILE_LIST "${SOURCE_PATH}/LICENSE")
