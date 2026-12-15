# The Flutter tooling requires that developers have CMake 3.10 or later
# installed. You should not increase this version, as doing so will cause
# the plugin to fail to compile for some customers of the plugin.
cmake_minimum_required(VERSION 3.10)

project(real_estate_ffi_library VERSION 1.0.0 LANGUAGES C)

add_library(real_estate_ffi SHARED
  "real_estate.c"
)

set_target_properties(real_estate_ffi PROPERTIES
  PUBLIC_HEADER real_estate.h
  OUTPUT_NAME "real_estate_ffi"
  C_STANDARD 11
  C_STANDARD_REQUIRED ON
)

target_compile_definitions(real_estate_ffi PUBLIC DART_SHARED_LIB)
target_compile_definitions(real_estate_ffi PRIVATE RE_SHARED RE_BUILDING_LIBRARY)

if(MSVC)
  # Persian/English labels are UTF-8 string literals in real_estate.c.
  target_compile_options(real_estate_ffi PRIVATE /utf-8)
endif()

if (UNIX)
  target_link_libraries(real_estate_ffi PUBLIC m)
endif()

if (ANDROID)
  # Support Android 15 16k page size
  target_link_options(real_estate_ffi PRIVATE "-Wl,-z,max-page-size=16384")
endif()
