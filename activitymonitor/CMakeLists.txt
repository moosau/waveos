cmake_minimum_required(VERSION 3.21)
project(waveos-activitymonitor VERSION 0.1 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)
set(CMAKE_AUTORCC ON)

# The interface is QML on WaveOS.Design, loaded from Qt's QML import path where the design
# stage installed it; nothing links to it. The processes are read from /proc; each one's
# network traffic comes from libksysguard's network helper (libksysguard-bin), the apps'
# names and icons from their launcher entries (KService), and logind's list of what keeps
# the computer awake over D-Bus.
find_package(Qt6 6.7 REQUIRED COMPONENTS Core Gui DBus Network Qml Quick QuickControls2 Widgets)
find_package(KF6Service REQUIRED)
# The window manager draws the window's shadow.
find_package(KF6WindowSystem REQUIRED)
qt_standard_project_setup(REQUIRES 6.7)

qt_add_executable(waveos-activitymonitor
    src/main.cpp
    src/Monitor.cpp
    src/Monitor.h
    ../shared/ThemeIcons.cpp
    ../shared/ThemeIcons.h
)
target_include_directories(waveos-activitymonitor PRIVATE src ../shared)
# Where libksysguard's network helper is: Debian's and Ubuntu's put it under the
# architecture's libexec.
find_program(KSYSGUARD_NETWORK_HELPER ksgrd_network_helper
    PATHS /usr/lib/x86_64-linux-gnu/libexec/ksysguard /usr/lib/libexec/ksysguard /usr/libexec/ksysguard NO_DEFAULT_PATH)
if(NOT KSYSGUARD_NETWORK_HELPER)
    set(KSYSGUARD_NETWORK_HELPER /usr/lib/x86_64-linux-gnu/libexec/ksysguard/ksgrd_network_helper)
endif()
target_compile_definitions(waveos-activitymonitor PRIVATE KSYSGUARD_NETWORK_HELPER="${KSYSGUARD_NETWORK_HELPER}")

set_source_files_properties(qml/Look.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
qt_add_qml_module(waveos-activitymonitor
    URI WaveOSActivityMonitor
    VERSION 1.0
    DEPENDENCIES
        WaveOS.Design
    SOURCES
        src/WindowShadow.cpp
        src/WindowShadow.h
    QML_FILES
        qml/Main.qml
        qml/Look.qml
        qml/AppMenuBar.qml
        qml/ProcessTable.qml
        qml/Footer.qml
        qml/Graph.qml
        qml/Inspector.qml
)

# The toolbar's symbols: WaveOS's own drawings (symbols/), and the shared magnifier.
qt_add_resources(waveos-activitymonitor "symbols" PREFIX "/symbols" BASE symbols FILES
    symbols/stop.svg symbols/info-circle.svg symbols/more.svg)
set_source_files_properties(../shared/symbols/magnifier.svg PROPERTIES QT_RESOURCE_ALIAS magnifier.svg)
qt_add_resources(waveos-activitymonitor "shared_symbols" PREFIX "/symbols" FILES ../shared/symbols/magnifier.svg)

target_link_libraries(waveos-activitymonitor PRIVATE
    Qt6::Gui Qt6::DBus Qt6::Network Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::Widgets
    KF6::Service KF6::WindowSystem)

install(TARGETS waveos-activitymonitor RUNTIME DESTINATION bin)
install(FILES org.waveos.ActivityMonitor.desktop DESTINATION share/applications)
