cmake_minimum_required(VERSION 3.16)
project(waveos-decoration LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

# Before the KDE modules, which otherwise pick install paths for Qt 5.
set(QT_MAJOR_VERSION 6)
find_package(ECM REQUIRED NO_MODULE)
set(CMAKE_MODULE_PATH ${ECM_MODULE_PATH})
include(KDEInstallDirs)
include(KDECMakeSettings)

find_package(Qt6 REQUIRED COMPONENTS Core Gui)
find_package(KF6CoreAddons REQUIRED)
find_package(KDecoration3 REQUIRED)

# How a window looks (look.h) and its buttons are shared with WaveOS's own programs.
set(SHARED_WINDOW ${CMAKE_CURRENT_SOURCE_DIR}/../../framework/window)
add_library(waveosdecoration MODULE decoration.cpp button.cpp shadow.cpp ${SHARED_WINDOW}/buttons.cpp)
target_include_directories(waveosdecoration PRIVATE ${SHARED_WINDOW})
# KWin finds a decoration by the name of its file.
set_target_properties(waveosdecoration PROPERTIES OUTPUT_NAME org.waveos.decoration PREFIX "")
target_link_libraries(waveosdecoration PRIVATE Qt6::Gui KF6::CoreAddons KDecoration3::KDecoration)

install(TARGETS waveosdecoration DESTINATION ${KDE_INSTALL_PLUGINDIR}/org.kde.kdecoration3)
