# OpenSpace Mac port (P8): builds ERFA's sources as unofficial::erfa::erfa
cmake_minimum_required(VERSION 3.21)
project(erfa LANGUAGES C)

file(GLOB ERFA_SOURCES CONFIGURE_DEPENDS src/*.c)
# erfaversion.c needs autotools' config.h; the two t_erfa files are ERFA's test program
list(FILTER ERFA_SOURCES EXCLUDE REGEX "/(erfaversion|t_erfa_c|t_erfa_c_extra)\\.c$")

add_library(erfa STATIC ${ERFA_SOURCES})
target_include_directories(erfa PUBLIC
  $<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}/src>
  $<INSTALL_INTERFACE:include/erfa>
)
install(TARGETS erfa EXPORT unofficial-erfa-targets ARCHIVE DESTINATION lib)
install(
  FILES src/erfa.h src/erfam.h src/erfaextra.h src/erfadatextra.h
  DESTINATION include/erfa
)
install(
  EXPORT unofficial-erfa-targets
  NAMESPACE unofficial::erfa::
  FILE unofficial-erfa-config.cmake
  DESTINATION share/unofficial-erfa
)
