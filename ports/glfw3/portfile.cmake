# OpenSpace Mac port overlay: build the locally patched GLFW checkout (patches/glfw).
# scripts/build-all.sh substitutes @WORK@ and @EGL_LIB@ when it copies this port into the
# work tree: the absolute libEGL path in the work tree, or for the app bundle (PRODUCT=1)
# @rpath/libEGL.1.dylib, which dlopen resolves through OpenSpace's own rpaths.
set(SOURCE_PATH "@WORK@/src/glfw")
set(EGL_LIB "@EGL_LIB@")
# The libEGL path is passed through a force-included header, because
# escaped quotes in -D flags do not survive vcpkg's argument handling.
set(EGL_HDR "${CURRENT_BUILDTREES_DIR}/osmac_egl_path.h")
file(WRITE "${EGL_HDR}" "#define _GLFW_EGL_LIBRARY \"${EGL_LIB}\"\n")
vcpkg_cmake_configure(
    SOURCE_PATH "${SOURCE_PATH}"
    OPTIONS
        -DGLFW_BUILD_EXAMPLES=OFF
        -DGLFW_BUILD_TESTS=OFF
        -DGLFW_BUILD_DOCS=OFF
        "-DCMAKE_C_FLAGS=-include ${EGL_HDR}"
)
vcpkg_cmake_install()
vcpkg_cmake_config_fixup(CONFIG_PATH lib/cmake/glfw3)
vcpkg_fixup_pkgconfig()
file(REMOVE_RECURSE "${CURRENT_PACKAGES_DIR}/debug/include")
vcpkg_install_copyright(FILE_LIST "${SOURCE_PATH}/LICENSE.md")
