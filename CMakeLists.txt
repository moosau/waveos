cmake_minimum_required(VERSION 3.24)
file(STRINGS "${CMAKE_CURRENT_SOURCE_DIR}/VERSION" WAVEOS_VERSION LIMIT_COUNT 1)
project(WaveOS VERSION ${WAVEOS_VERSION} LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

set(WAVEOS_PROFILE "standalone" CACHE STRING "standalone or desktop")
set_property(CACHE WAVEOS_PROFILE PROPERTY STRINGS standalone desktop)

if(WAVEOS_PROFILE STREQUAL "desktop")
    # Separate build directories preserve each app's Qt module registration,
    # compiler options and installation manifest. No system changes here.
    file(STRINGS core/components.tsv components)
    set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS core/components.tsv)
    function(waveos_component name path)
        add_custom_target(waveos-${name} ALL
            COMMAND ${CMAKE_COMMAND} -E env WAVEOS_BUILD_DIR=${CMAKE_BINARY_DIR}/components
                sh "${CMAKE_SOURCE_DIR}/${path}/build.sh"
            USES_TERMINAL VERBATIM)
    endfunction()
    waveos_component(design framework/design)
    foreach(component IN LISTS components)
        string(REGEX MATCH "^([a-z]+)[ 	]+(apps/[a-z]+)$" valid "${component}")
        if(NOT valid)
            message(FATAL_ERROR "Invalid component: ${component}")
        endif()
        set(name "${CMAKE_MATCH_1}")
        waveos_component("${name}" "${CMAKE_MATCH_2}")
        add_dependencies(waveos-${name} waveos-design)
    endforeach()
    waveos_component(shell desktop/shell)
    waveos_component(setup system/setup)
    waveos_component(compositor compositor)
    waveos_component(screens system/screens)
    add_dependencies(waveos-shell waveos-design)
    add_dependencies(waveos-setup waveos-design)
    return()
elseif(NOT WAVEOS_PROFILE STREQUAL "standalone")
    message(FATAL_ERROR "Unknown WAVEOS_PROFILE")
endif()

find_package(Qt6 6.6 REQUIRED COMPONENTS Quick QuickControls2 ShaderTools)
qt_standard_project_setup(REQUIRES 6.6)
# Keep the binary paths consumed by the development session installer.
add_subdirectory(experiments/kit packages/waveos-kit)
add_subdirectory(experiments/prefs packages/waveos-prefs)
add_subdirectory(experiments/fallback-shell packages/waveos-fallback-shell)
file(COPY experiments/fallback-shell/assets DESTINATION "${CMAKE_BINARY_DIR}/packages/waveos-fallback-shell")
add_subdirectory(experiments/settings-compact apps/settings-compact)
add_subdirectory(experiments/gallery apps/gallery)
