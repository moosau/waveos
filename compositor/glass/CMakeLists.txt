# WaveOS's glass: KWin's blur effect (KWin 6.6.7, src/plugins/blur, GPL-2.0-or-later),
# made the Liquid Wave. What is behind glass is blurred as KWin blurs it,
# then bent at the glass's rounded edge, as a lens bends it, and lit along its rim, with
# the optics of whynotmake-it's liquid_glass_renderer (Apache-2.0; see NOTICE). Built
# against the installed KWin, loaded in place of its own blur (system/fixed-look's kwinrc).
cmake_minimum_required(VERSION 3.22)
project(waveos-glass CXX)
set(QT_MAJOR_VERSION 6)

find_package(ECM REQUIRED NO_MODULE)
set(CMAKE_MODULE_PATH ${ECM_MODULE_PATH})
include(KDEInstallDirs)
include(KDECMakeSettings)
include(KDECompilerSettings NO_POLICY_SCOPE)

find_package(Qt6 REQUIRED COMPONENTS Core Gui)
find_package(KF6 REQUIRED COMPONENTS CoreAddons Config ConfigWidgets)
find_package(KDecoration3 REQUIRED)
find_package(KWin REQUIRED)

set(CMAKE_CXX_STANDARD 23)
set(CMAKE_LIBRARY_OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/bin)

kcoreaddons_add_plugin(waveos_glass INSTALL_NAMESPACE "kwin/effects/plugins")
set(glass_SOURCES glass.cpp glass.h main.cpp glass.qrc)
kconfig_add_kcfg_files(glass_SOURCES glassconfig.kcfgc)
target_sources(waveos_glass PRIVATE ${glass_SOURCES})
# The shape of the glass, shared with the design system that asks for it (Squircle.h).
target_include_directories(waveos_glass PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/../../framework/design/src)
target_link_libraries(waveos_glass PRIVATE KWin::kwin KF6::ConfigGui KDecoration3::KDecoration Qt6::Core Qt6::Gui)
