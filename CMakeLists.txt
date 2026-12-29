# ------------------------------------------------------------------------------
# CMake for lua-utf8 for OneLuaPro
# ------------------------------------------------------------------------------
# Setup with Visual Studio 17 2022 generator for x64
# ------------------------------------------------------------------------------
# Visual Studio is a mutlti-configuration generator
# https://stackoverflow.com/questions/24460486/
#
# Basic instructions for out-of-source build
# ------------------------------------------
# mkdir build && cd build
# cmake .. -G "Visual Studio 17 2022" -A x64
# cmake --build . --config Release
# cmake --install . --config Release
# 
# Available architectures (-A ...) are: Win32, x64, ARM, ARM64

# ------------------------------------------------------------------------------
# General definitions
cmake_minimum_required(VERSION 3.31 FATAL_ERROR)

# ------------------------------------------------------------------------------
# find liblua installation and version info
if(NOT LUA_HINTS)
  if(WIN32)
    set(LUA_HINTS "c:/Apps")
  endif()
endif()
find_package(liblua REQUIRED CONFIG HINTS ${LUA_HINTS})
if(liblua_FOUND)
  message(STATUS "liblua version        : ${liblua_VERSION}")
  message(STATUS "liblua install prefix : ${LIBLUA_INSTALLDIR}")
  message(STATUS "liblua include dir    : ${LIBLUA_INCLUDEDIR}")
  message(STATUS "liblua lib dir        : ${LIBLUA_LIBDIR}")
else()
  message(FATAL_ERROR "Unable to find liblua version ${liblua_VERSION}.")
endif()
# Note: liblua_VERSION is set by find_package() directly. LIBLUA_INSTALLDIR,
# LIBLUA_INCLUDEDIR and LIBLUA_LIBDIR are set by libluaConfigVersion.cmake in
# <prefix>/share/cmake/liblua.

# ------------------------------------------------------------------------------
# Installation prefix directory - automatically set from find_package()
# Needs to be defined before project definition statement - for whatever reason
if(NOT CMAKE_INSTALL_PREFIX)
  set(CMAKE_INSTALL_PREFIX ${LIBLUA_INSTALLDIR})
endif()

# ------------------------------------------------------------------------------
# Project defintion
project(lua-utf8 LANGUAGES C)

# ------------------------------------------------------------------------------
# Other settings
set(CMAKE_VERBOSE_MAKEFILE ON)
if(NOT CMAKE_BUILD_TYPE)
  # Visual Studio generators irgore this setting
  set(CMAKE_BUILD_TYPE Release CACHE STRING "Build type" FORCE)
endif()
# create valiable with upper-case content out of CMAKE_BUILD_TYPE
string(TOUPPER ${CMAKE_BUILD_TYPE} CMAKE_BUILD_TYPE_UC)

# ------------------------------------------------------------------------------
# Setup GNU-alike installatin directories
include (GNUInstallDirs)
set(CMAKE_ARCHIVE_OUTPUT_DIRECTORY ${PROJECT_BINARY_DIR}/${CMAKE_INSTALL_LIBDIR})
set(CMAKE_LIBRARY_OUTPUT_DIRECTORY ${PROJECT_BINARY_DIR}/${CMAKE_INSTALL_LIBDIR})
set(CMAKE_RUNTIME_OUTPUT_DIRECTORY ${PROJECT_BINARY_DIR}/${CMAKE_INSTALL_BINDIR})
set(INSTALL_LIBDIR
  ${CMAKE_INSTALL_LIBDIR} CACHE PATH "Installation directory for libraries")
set(INSTALL_BINDIR
  ${CMAKE_INSTALL_BINDIR} CACHE PATH "Installation directory for executables")
set(INSTALL_INCLUDEDIR
  ${CMAKE_INSTALL_INCLUDEDIR} CACHE PATH "Installation directory for header files")
set(INSTALL_DOCDIR
  ${CMAKE_INSTALL_DOCDIR} CACHE PATH "Installation directory for documentation")
set(INSTALL_MANDIR
  ${CMAKE_INSTALL_MANDIR} CACHE PATH "Installation directory for manpages")
set(INSTALL_DATAROOTDIR
  ${CMAKE_INSTALL_DATAROOTDIR} CACHE PATH "Installation directory for data")
# Lua-specific installation dirs
set(INSTALL_TOP_CDIR
  ${INSTALL_LIBDIR}/lua/${liblua_VERSION_MAJOR}.${liblua_VERSION_MINOR})
set(INSTALL_TOP_LDIR
  ${INSTALL_DATAROOTDIR}/lua/${liblua_VERSION_MAJOR}.${liblua_VERSION_MINOR})

# ------------------------------------------------------------------------------
# lua-utf8 DLL
add_library(lua-utf8 SHARED)
# setup lua include directory
target_include_directories(lua-utf8 PRIVATE ${LIBLUA_INCLUDEDIR})
# plattform-independend sources
target_sources(lua-utf8 PRIVATE lutf8lib.c unidata.h)
# setup platform-specific sources, compile and linker options
if(WIN32 AND NOT MinGW)
  # Important definitions for DLL and symbol export
  target_compile_definitions(lua-utf8 PRIVATE
    LUA_BUILD_AS_DLL LUA_LIB
    _WINDLL _WIN32 _CRT_SECURE_NO_WARNINGS
  )
  # set deviating library output name
  set_target_properties(lua-utf8 PROPERTIES PREFIX "")
  set_target_properties(lua-utf8 PROPERTIES OUTPUT_NAME lua-utf8)
  # Compile options
  target_link_directories(lua-utf8 PRIVATE ${LIBLUA_LIBDIR})
  target_link_libraries(lua-utf8 PRIVATE liblua)
else()
  message(FATAL_ERROR "Not yet fully implemented.")
endif()
# Install
install(TARGETS lua-utf8 RUNTIME DESTINATION "${INSTALL_TOP_CDIR}")

# ------------------------------------------------------------------------------
# Versions for the documentation
file(STRINGS lutf8lib.c LUTF8_VERSION
  REGEX "^#define LU_VERSION \"" LIMIT_COUNT 1)
string(REGEX REPLACE "^#define LU_VERSION \"([^\"]*)\".*" "\\1"
  LUTF8_VERSION "${LUTF8_VERSION}")
file(STRINGS unidata.h UNICODE_VERSION REGEX "from Unicode [0-9]" LIMIT_COUNT 1)
string(REGEX REPLACE ".*from Unicode ([0-9]+)\\..*" "\\1"
  UNICODE_VERSION "${UNICODE_VERSION}")
if(NOT LUTF8_VERSION OR NOT UNICODE_VERSION)
  message(FATAL_ERROR "No version found in lutf8lib.c or unidata.h.")
endif()
set(LUA_VERSION_SHORT "${liblua_VERSION_MAJOR}.${liblua_VERSION_MINOR}")
message(STATUS "lua-utf8 version      : ${LUTF8_VERSION}")
message(STATUS "Unicode version       : ${UNICODE_VERSION}")

# ------------------------------------------------------------------------------
# Documentation (Pandoc)
# lua-utf8.html = doc/lua-utf8.md.in + the functions described in README.md. The
# filter doc/lua-utf8.lua joins them and compares them with lutf8lib.c.
find_program(PANDOC_EXECUTABLE pandoc DOC "Path to pandoc executable")
if(NOT PANDOC_EXECUTABLE)
  message(FATAL_ERROR "Pandoc not found, it is needed to create lua-utf8.html.")
endif()
set(DOC_SOURCE "${PROJECT_BINARY_DIR}/lua-utf8.md")
configure_file(doc/lua-utf8.md.in "${DOC_SOURCE}" @ONLY)
set(DOC_HTML "${PROJECT_BINARY_DIR}/lua-utf8.html")
add_custom_command(
  OUTPUT "${DOC_HTML}"
  COMMAND ${PANDOC_EXECUTABLE} "${DOC_SOURCE}"
  -f gfm -t html5 -s --metadata title=lua-utf8 --metadata lang=en
  --metadata readme=README.md --metadata source=lutf8lib.c
  --lua-filter doc/lua-utf8.lua --toc --toc-depth=2
  --embed-resources --css doc/lua-utf8.css -o "${DOC_HTML}"
  DEPENDS "${DOC_SOURCE}" README.md lutf8lib.c
  doc/lua-utf8.lua doc/lua-utf8.css
  WORKING_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}"
  COMMENT "Converting lua-utf8.md to lua-utf8.html"
  VERBATIM
)
add_custom_target(lua_utf8_doc ALL DEPENDS "${DOC_HTML}")

# ------------------------------------------------------------------------------
# Install docs and samples
install(FILES "${DOC_HTML}" DESTINATION "${INSTALL_DOCDIR}")
install(FILES
  test.lua test_compat.lua test_pm.lua GraphemeBreakTest.txt NormalizationTest.txt
  unidata.h # test.lua compares its Unicode version with the two .txt files
  DESTINATION "${INSTALL_DOCDIR}/test")
