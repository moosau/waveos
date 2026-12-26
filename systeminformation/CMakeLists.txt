cmake_minimum_required(VERSION 3.21)
project(waveos-systeminformation VERSION 0.1 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)
set(CMAKE_AUTORCC ON)

# The interface is QML on WaveOS.Design, loaded from Qt's QML import path where the design
# stage installed it; nothing links to it. The report is read from /sys and /proc, from
# lspci, lsusb, nmcli, lpstat and fc-list where they are installed, and from BlueZ over the
# system bus.
find_package(Qt6 6.7 REQUIRED COMPONENTS Core Gui DBus Qml Quick QuickControls2 Widgets)
# The window manager draws the window's shadow.
find_package(KF6WindowSystem REQUIRED)
qt_standard_project_setup(REQUIRES 6.7)

qt_add_executable(waveos-systeminformation
    src/main.cpp
    src/SystemInfo.cpp
    src/SystemInfo.h
    ../shared/ThemeIcons.cpp
    ../shared/ThemeIcons.h
)
target_include_directories(waveos-systeminformation PRIVATE src ../shared)

qt_add_qml_module(waveos-systeminformation
    URI WaveOSSystemInformation
    VERSION 1.0
    DEPENDENCIES
        WaveOS.Design
    SOURCES
        src/WindowShadow.cpp
        src/WindowShadow.h
        src/Clipboard.h
    QML_FILES
        qml/Main.qml
        qml/AppMenuBar.qml
        qml/Report.qml
)

# The path bar's computer, WaveOS's own drawing.
qt_add_resources(waveos-systeminformation "symbols" PREFIX "/symbols" BASE symbols FILES symbols/computer.svg)

target_link_libraries(waveos-systeminformation PRIVATE
    Qt6::Gui Qt6::DBus Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::Widgets KF6::WindowSystem)

install(TARGETS waveos-systeminformation RUNTIME DESTINATION bin)
install(FILES org.waveos.SystemInformation.desktop DESTINATION share/applications)
