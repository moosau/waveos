cmake_minimum_required(VERSION 3.21)
project(waveos-passwords VERSION 0.1 LANGUAGES CXX)

include(../../framework/application.cmake)

# The interface is QML on WaveOS.Design, loaded from Qt's QML import path where the design
# stage installed it; nothing links to it. The keyring is the Secret Service and the Wi-Fi
# passwords NetworkManager's, both over D-Bus (Qt DBus), so no keyring library is needed.
# Widgets: the desktop's file dialogs for importing and exporting.
find_package(Qt6 6.7 REQUIRED COMPONENTS Core Gui DBus Qml Quick QuickControls2 Widgets)
# The window manager draws the window's shadow.
find_package(KF6WindowSystem REQUIRED)
qt_standard_project_setup(REQUIRES 6.7)

qt_add_executable(waveos-passwords
    src/main.cpp
    # Shared by WaveOS's programs: the system's icons by name.
    ../../framework/ThemeIcons.cpp
    ../../framework/ThemeIcons.h
)
target_include_directories(waveos-passwords PRIVATE src ../../framework)

# Passwords' own layout figures are a singleton; every colour, font and control comes from
# WaveOS.Design.
set_source_files_properties(qml/Look.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
qt_add_qml_module(waveos-passwords
    URI WaveOSPasswords
    VERSION 1.0
    DEPENDENCIES
        WaveOS.Design
    SOURCES
        src/AccountAuth.cpp
        src/Keyring.cpp
        src/Keyring.h
        src/PasswordModel.cpp
        src/PasswordModel.h
        ${WAVEOS_WINDOW_SOURCES}
    QML_FILES
        qml/Main.qml
        qml/Look.qml
        qml/AppMenuBar.qml
        qml/Sidebar.qml
        qml/Tile.qml
        qml/EntryList.qml
        qml/EntryRow.qml
        qml/Monogram.qml
        qml/Detail.qml
        qml/DetailRow.qml
        qml/Card.qml
        qml/CodeView.qml
        qml/EntrySheet.qml
        qml/LockedView.qml
)

# Passwords' symbols, WaveOS's own line drawings (symbols/), and the shared ones.
file(GLOB passwords_symbols RELATIVE ${CMAKE_CURRENT_SOURCE_DIR} symbols/*.svg ../../framework/symbols/plus.svg ../../framework/symbols/wifi.svg)
foreach(symbol ${passwords_symbols})
    get_filename_component(symbol_name ${symbol} NAME)
    set_source_files_properties(${symbol} PROPERTIES QT_RESOURCE_ALIAS ${symbol_name})
endforeach()
qt_add_resources(waveos-passwords "symbols" PREFIX "/symbols" FILES ${passwords_symbols})

target_link_libraries(waveos-passwords PRIVATE
    Qt6::Gui Qt6::DBus Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::Widgets KF6::WindowSystem)

install(TARGETS waveos-passwords RUNTIME DESTINATION bin)
install(FILES org.waveos.Passwords.desktop DESTINATION share/applications)

waveos_window(waveos-passwords)
