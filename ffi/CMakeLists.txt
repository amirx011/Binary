cmake_minimum_required(VERSION 3.16)

project(real_estate_ffi VERSION 1.0.0 LANGUAGES C)

option(RE_BUILD_SHARED "Build the shared FFI library" ON)
option(RE_BUILD_STATIC "Build a static FFI library (iOS/embedding)" OFF)
option(RE_BUILD_TOOLS "Build the small command-line predictor" ON)

set(RE_SOURCES src/real_estate.c)
set(RE_PUBLIC_INCLUDE ${CMAKE_CURRENT_SOURCE_DIR}/include)

function(re_configure_target target)
    target_include_directories(${target}
        PUBLIC
            $<BUILD_INTERFACE:${RE_PUBLIC_INCLUDE}>
            $<INSTALL_INTERFACE:include>
    )
    target_compile_features(${target} PUBLIC c_std_11)
    set_target_properties(${target} PROPERTIES
        C_STANDARD 11
        C_STANDARD_REQUIRED ON
        C_EXTENSIONS OFF
    )
    if(MSVC)
        target_compile_options(${target} PRIVATE /W4 /utf-8)
    else()
        target_compile_options(${target} PRIVATE -Wall -Wextra -Wpedantic)
    endif()
    if(UNIX)
        target_link_libraries(${target} PUBLIC m)
    endif()
endfunction()

if(RE_BUILD_SHARED)
    add_library(real_estate SHARED ${RE_SOURCES})
    re_configure_target(real_estate)
    target_compile_definitions(real_estate PRIVATE RE_SHARED RE_BUILDING_LIBRARY)
    # Consumers of the CMake target need RE_SHARED so the header picks
    # __declspec(dllimport) on Windows / default visibility on ELF.
    target_compile_definitions(real_estate INTERFACE RE_SHARED)
    set_target_properties(real_estate PROPERTIES
        OUTPUT_NAME real_estate
        VERSION ${PROJECT_VERSION}
        SOVERSION 1
        WINDOWS_EXPORT_ALL_SYMBOLS OFF
    )
    if(APPLE)
        set_target_properties(real_estate PROPERTIES
            INSTALL_NAME_DIR "@rpath"
            BUILD_WITH_INSTALL_RPATH ON
        )
    endif()
endif()

if(RE_BUILD_STATIC)
    add_library(real_estate_static STATIC ${RE_SOURCES})
    re_configure_target(real_estate_static)
    set_target_properties(real_estate_static PROPERTIES OUTPUT_NAME real_estate_static)
endif()

if(RE_BUILD_TOOLS)
    if(TARGET real_estate)
        set(RE_LINK_TARGET real_estate)
    elseif(TARGET real_estate_static)
        set(RE_LINK_TARGET real_estate_static)
    else()
        message(FATAL_ERROR "Enable RE_BUILD_SHARED or RE_BUILD_STATIC to build tools.")
    endif()
    add_executable(real_estate_predict tools/predict.c)
    target_link_libraries(real_estate_predict PRIVATE ${RE_LINK_TARGET})
    if(MSVC)
        target_compile_options(real_estate_predict PRIVATE /utf-8)
    endif()
endif()

include(GNUInstallDirs)

if(TARGET real_estate)
    install(TARGETS real_estate
        EXPORT real_estate_targets
        LIBRARY DESTINATION ${CMAKE_INSTALL_LIBDIR}
        RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR}
        ARCHIVE DESTINATION ${CMAKE_INSTALL_LIBDIR}
    )
endif()

if(TARGET real_estate_static)
    install(TARGETS real_estate_static
        EXPORT real_estate_targets
        ARCHIVE DESTINATION ${CMAKE_INSTALL_LIBDIR}
    )
endif()

install(FILES include/real_estate.h DESTINATION ${CMAKE_INSTALL_INCLUDEDIR})

if(TARGET real_estate_targets)
    install(EXPORT real_estate_targets
        FILE real_estateTargets.cmake
        NAMESPACE real_estate::
        DESTINATION ${CMAKE_INSTALL_LIBDIR}/cmake/real_estate
    )
endif()
