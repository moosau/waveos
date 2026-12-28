cmake_minimum_required(VERSION 3.22)
project(waveos-screens-seat CXX)
set(QT_MAJOR_VERSION 6)

find_package(ECM REQUIRED NO_MODULE)
set(CMAKE_MODULE_PATH ${ECM_MODULE_PATH})
include(KDEInstallDirs)
include(KDECMakeSettings)
include(KDECompilerSettings NO_POLICY_SCOPE)

find_package(Qt6 REQUIRED COMPONENTS Core Gui Widgets Quick)
find_package(KF6 REQUIRED COMPONENTS CoreAddons)
find_package(KWin REQUIRED)

set(CMAKE_CXX_STANDARD 23)
set(CMAKE_LIBRARY_OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/bin)
kcoreaddons_add_plugin(waveos-screens-seat INSTALL_NAMESPACE "kwin/plugins")
target_sources(waveos-screens-seat PRIVATE main.cpp libinputbackend.h)
# The plugin refuses to run in a KWin of any other version.
target_compile_definitions(waveos-screens-seat PRIVATE WAVEOS_KWIN_VERSION="${KWin_VERSION}")
target_link_libraries(waveos-screens-seat PRIVATE KWin::kwin Qt6::Core)
