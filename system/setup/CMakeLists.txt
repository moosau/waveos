cmake_minimum_required(VERSION 3.21)
project(waveos-setup VERSION 0.1 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

find_package(Qt6 6.8 REQUIRED COMPONENTS Core Gui DBus Multimedia Network Qml Quick QuickControls2)
# The look and the accent colour are read from, and watched in, kdeglobals; so are the
# accessibility settings Setup offers.
find_package(KF6Config REQUIRED)
qt_standard_project_setup(REQUIRES 6.8)

qt_add_executable(waveos-setup
    src/main.cpp
    # The accessibility features, the time zone and its map.
    src/Access.cpp
    src/Access.h
    src/TimeZones.cpp
    src/TimeZones.h
    # Shared by WaveOS's programs.
    ../../framework/ThemeIcons.cpp
    ../../framework/ThemeIcons.h
    ../../framework/appearance/Appearance.cpp
    ../../framework/appearance/Appearance.h
    ../../framework/wallpaper/Wallpapers.cpp
    ../../framework/wallpaper/Wallpapers.h
    ../../framework/network/Network.cpp
    ../../framework/network/Network.h
)
target_include_directories(waveos-setup PRIVATE src ../../framework ../../framework/appearance ../../framework/wallpaper ../../framework/network)

# The interface, drawn with the design system, WaveOS.Design, which the install script's
# design stage puts in Qt's QML import path before this is built; nothing links to it.
# Look.qml is the one place Setup's own sizes and places are kept.
set_source_files_properties(qml/Look.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
qt_add_qml_module(waveos-setup
    URI WaveOSSetup
    VERSION 1.0
    QML_FILES
        qml/Setup.qml
        qml/Look.qml
        qml/Step.qml
        qml/LookCard.qml
        qml/Hello.qml
        qml/AccessibilityStep.qml
        qml/WiFiStep.qml
        qml/TimeZoneStep.qml
)

# The symbols: WaveOS's shared ones (shared/symbols: accessibility, Wi-Fi, the lock) and
# Setup's own (symbols: the four kinds of accessibility feature), all under qrc:/symbols.
file(GLOB waveos_symbols RELATIVE ${CMAKE_CURRENT_SOURCE_DIR} ../../framework/symbols/*.svg symbols/*.svg)
foreach(symbol ${waveos_symbols})
    get_filename_component(symbol_name ${symbol} NAME)
    set_source_files_properties(${symbol} PROPERTIES QT_RESOURCE_ALIAS ${symbol_name})
endforeach()
qt_add_resources(waveos-setup "symbols" PREFIX "/symbols" FILES ${waveos_symbols})

target_link_libraries(waveos-setup PRIVATE KF6::ConfigCore Qt6::Gui Qt6::DBus Qt6::Multimedia Qt6::Network Qt6::Qml Qt6::Quick Qt6::QuickControls2)

install(TARGETS waveos-setup RUNTIME DESTINATION bin)
install(FILES waveos-setup.desktop DESTINATION share/applications)
