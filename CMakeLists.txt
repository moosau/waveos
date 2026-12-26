cmake_minimum_required(VERSION 3.24)
project(WaveOS VERSION 0.10.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

find_package(Qt6 6.6 REQUIRED COMPONENTS Quick QuickControls2 ShaderTools)
qt_standard_project_setup(REQUIRES 6.6)

add_subdirectory(packages/waveos-kit)
add_subdirectory(packages/waveos-prefs)
add_subdirectory(packages/waveos-fallback-shell)
add_subdirectory(apps/settings-compact)
add_subdirectory(apps/gallery)
