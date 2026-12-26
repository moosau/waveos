cmake_minimum_required(VERSION 3.21)
project(waveos-console VERSION 0.1 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)
set(CMAKE_AUTORCC ON)

# The interface is QML on WaveOS.Design, loaded from Qt's QML import path where the design
# stage installed it; nothing links to it. The messages and crash reports are read from
# the journal with libsystemd's sd-journal (libsystemd-dev).
find_package(Qt6 6.7 REQUIRED COMPONENTS Core Gui Qml Quick QuickControls2 Widgets)
find_package(PkgConfig REQUIRED)
pkg_check_modules(SYSTEMD REQUIRED IMPORTED_TARGET libsystemd)
# The window manager draws the window's shadow.
find_package(KF6WindowSystem REQUIRED)
qt_standard_project_setup(REQUIRES 6.7)

qt_add_executable(waveos-console
    src/main.cpp
    src/Journal.cpp
    src/Journal.h
    ../shared/ThemeIcons.cpp
    ../shared/ThemeIcons.h
)
target_include_directories(waveos-console PRIVATE src ../shared)

set_source_files_properties(qml/Look.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
qt_add_qml_module(waveos-console
    URI WaveOSConsole
    VERSION 1.0
    DEPENDENCIES
        WaveOS.Design
    SOURCES
        src/WindowShadow.cpp
        src/WindowShadow.h
        src/Clipboard.h
    QML_FILES
        qml/Main.qml
        qml/Look.qml
        qml/AppMenuBar.qml
        qml/MessageTable.qml
        qml/Detail.qml
)

# WaveOS's own drawings of Console's symbols.
file(GLOB console_symbols RELATIVE ${CMAKE_CURRENT_SOURCE_DIR} symbols/*.svg)
qt_add_resources(waveos-console "symbols" PREFIX "/symbols" BASE symbols FILES ${console_symbols})

target_link_libraries(waveos-console PRIVATE
    Qt6::Gui Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::Widgets PkgConfig::SYSTEMD KF6::WindowSystem)

install(TARGETS waveos-console RUNTIME DESTINATION bin)
install(FILES org.waveos.Console.desktop DESTINATION share/applications)
