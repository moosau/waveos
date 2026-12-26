cmake_minimum_required(VERSION 3.21)
project(waveos-diskutility VERSION 0.1 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)
set(CMAKE_AUTORCC ON)

# The interface is QML on WaveOS.Design, loaded from Qt's QML import path where the design
# stage installed it; nothing links to it. The disks are UDisks2's, over the system bus.
find_package(Qt6 6.7 REQUIRED COMPONENTS Core Gui DBus Qml Quick QuickControls2 Widgets)
# The window manager draws the window's shadow.
find_package(KF6WindowSystem REQUIRED)
qt_standard_project_setup(REQUIRES 6.7)

qt_add_executable(waveos-diskutility
    src/main.cpp
    src/Disks.cpp
    src/Disks.h
    ../shared/ThemeIcons.cpp
    ../shared/ThemeIcons.h
)
target_include_directories(waveos-diskutility PRIVATE src ../shared)

set_source_files_properties(qml/Look.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
qt_add_qml_module(waveos-diskutility
    URI WaveOSDiskUtility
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
        qml/Sidebar.qml
        qml/Overview.qml
        qml/FirstAid.qml
        qml/EraseSheet.qml
        qml/PartitionSheet.qml
        qml/InfoSheet.qml
)

# WaveOS's own drawings: the toolbar's and sidebar's symbols, and the disks' pictures.
file(GLOB diskutility_symbols RELATIVE ${CMAKE_CURRENT_SOURCE_DIR} symbols/*.svg)
qt_add_resources(waveos-diskutility "symbols" PREFIX "/symbols" BASE symbols FILES ${diskutility_symbols})
file(GLOB diskutility_images RELATIVE ${CMAKE_CURRENT_SOURCE_DIR} images/*.svg)
qt_add_resources(waveos-diskutility "images" PREFIX "/images" BASE images FILES ${diskutility_images})

target_link_libraries(waveos-diskutility PRIVATE
    Qt6::Gui Qt6::DBus Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::Widgets KF6::WindowSystem)

install(TARGETS waveos-diskutility RUNTIME DESTINATION bin)
install(FILES org.waveos.DiskUtility.desktop DESTINATION share/applications)
