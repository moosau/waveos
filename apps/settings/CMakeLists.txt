cmake_minimum_required(VERSION 3.21)
project(waveos-settings VERSION 0.1 LANGUAGES CXX)

include(../../framework/application.cmake)

find_package(Qt6 6.5 REQUIRED COMPONENTS Core Gui DBus Multimedia Network Qml Quick QuickControls2 Widgets)
# The window manager draws the window's shadow; this is how it is asked to.
find_package(KF6WindowSystem REQUIRED)
# Settings files the desktop's programs read, and the app database (default apps,
# login items).
find_package(KF6Config REQUIRED)
find_package(KF6Service REQUIRED)
qt_standard_project_setup(REQUIRES 6.5)

qt_add_executable(waveos-settings
    src/main.cpp
    src/System.cpp
    src/System.h
    # Shared by WaveOS's programs.
    ../../framework/ThemeIcons.cpp
    ../../framework/ThemeIcons.h
    ../../framework/wallpaper/Wallpapers.cpp
    ../../framework/wallpaper/Wallpapers.h
    ../../framework/appearance/Appearance.cpp
    ../../framework/appearance/Appearance.h
    ../../framework/network/Network.cpp
    ../../framework/network/Network.h
    ../../framework/accounts/Accounts.cpp
    ../../framework/accounts/Accounts.h
    ../../framework/power/Battery.cpp
    ../../framework/power/Battery.h
    ../../framework/updates/Updates.cpp
    ../../framework/updates/Updates.h
    # The pages' backends.
    src/Prefs.cpp
    src/Prefs.h
    src/Inputs.cpp
    src/Inputs.h
    src/Keyboard.cpp
    src/Keyboard.h
    src/Shortcuts.cpp
    src/Shortcuts.h
    src/Bluetooth.cpp
    src/Bluetooth.h
    src/Applications.cpp
    src/Applications.h
    src/Printers.cpp
    src/Printers.h
    src/Firewall.cpp
    src/Firewall.h
    src/Region.cpp
    src/Region.h
    src/Controllers.cpp
    src/Controllers.h
    src/Sound.cpp
    src/Sound.h
    src/Dock.cpp
    src/Dock.h
    src/Machine.cpp
    src/Machine.h
    src/Privacy.cpp
    src/Privacy.h
)
target_include_directories(waveos-settings PRIVATE src ../../framework ../../framework/wallpaper ../../framework/appearance ../../framework/network ../../framework/accounts ../../framework/power ../../framework/audio ../../framework/updates)

# The interface. It is drawn with the design system, the WaveOS.Design QML module (its
# controls, containers and Tokens), which the `design` stage of install.sh installs into
# Qt's QML import path before this is built; it is loaded at run time, not linked.
# Look.qml keeps only Settings' own layout: the sizes and places of things that are
# Settings'.
set_source_files_properties(qml/Look.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
# WaveOS's mark, which the shell draws too: the picture of a release in Software Update.
set_source_files_properties(../../framework/brand/WaveOSMark.qml PROPERTIES QT_RESOURCE_ALIAS WaveOSMark.qml)
qt_add_qml_module(waveos-settings
    URI WaveOSSettings
    VERSION 1.0
    # For the QML tools: what the module's files import.
    DEPENDENCIES
        WaveOS.Design
    SOURCES
        ${WAVEOS_WINDOW_SOURCES}
    QML_FILES
        qml/Main.qml
        qml/AppMenuBar.qml
        qml/Look.qml
        qml/Sidebar.qml
        qml/Pane.qml
        qml/Group.qml
        qml/Setting.qml
        qml/Choice.qml
        qml/WallpaperTile.qml
        qml/Picker.qml
        qml/panes/Appearance.qml
        qml/panes/Wallpaper.qml
        qml/panes/Sound.qml
        qml/panes/Network.qml
        qml/panes/Displays.qml
        qml/panes/Users.qml
        qml/panes/Battery.qml
        qml/panes/About.qml
        qml/Note.qml
        qml/Range.qml
        qml/Chooser.qml
        qml/panes/Bluetooth.qml
        qml/panes/Firewall.qml
        qml/panes/Region.qml
        qml/panes/Accessibility.qml
        qml/panes/DefaultApps.qml
        qml/panes/NightShift.qml
        qml/panes/Notifications.qml
        qml/panes/LockScreen.qml
        qml/panes/LoginItems.qml
        qml/panes/DesktopDock.qml
        qml/panes/MenuBar.qml
        qml/panes/Search.qml
        qml/panes/Focus.qml
        qml/panes/LoginPassword.qml
        qml/panes/Vpn.qml
        qml/panes/Storage.qml
        qml/panes/DateTime.qml
        qml/panes/Sharing.qml
        qml/panes/Privacy.qml
        qml/panes/ScreenTime.qml
        qml/panes/AppActivity.qml
        qml/panes/StartupDisk.qml
        qml/panes/TransferReset.qml
        qml/panes/Keyboard.qml
        qml/panes/Shortcuts.qml
        qml/panes/Mouse.qml
        qml/panes/Trackpad.qml
        qml/panes/Tablet.qml
        qml/panes/Controllers.qml
        qml/panes/Printers.qml
        qml/panes/SoftwareUpdate.qml
        qml/UpdateTonight.qml
        qml/PaneHeader.qml
        qml/Footer.qml
        qml/InfoButton.qml
        qml/BatteryChart.qml
        qml/UsageChart.qml
        qml/PaneHero.qml
        qml/panes/General.qml
        qml/panes/WiFi.qml
        qml/AccessibilityPage.qml
        qml/DeviceTable.qml
        qml/panes/AccessibilityScreenReader.qml
        qml/panes/AccessibilityZoom.qml
        qml/panes/AccessibilityDisplay.qml
        qml/panes/AccessibilityMotion.qml
        qml/panes/AccessibilityAudio.qml
        qml/panes/AccessibilityKeyboard.qml
        qml/panes/AccessibilityPointer.qml
        ../../framework/brand/WaveOSMark.qml
)

# The shared symbols (shared/symbols), filled as WaveOS's are: Sound's speakers.
file(GLOB waveos_symbols RELATIVE ${CMAKE_CURRENT_SOURCE_DIR} ../../framework/symbols/*.svg)
foreach(symbol ${waveos_symbols})
    get_filename_component(symbol_name ${symbol} NAME)
    set_source_files_properties(${symbol} PROPERTIES QT_RESOURCE_ALIAS ${symbol_name})
endforeach()
qt_add_resources(waveos-settings "symbols" PREFIX "/symbols" FILES ${waveos_symbols})
target_link_libraries(waveos-settings PRIVATE Qt6::Gui Qt6::DBus Qt6::Multimedia Qt6::Network Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::Widgets KF6::WindowSystem KF6::ConfigCore KF6::Service)

install(TARGETS waveos-settings RUNTIME DESTINATION bin)
install(FILES waveos-settings.desktop DESTINATION share/applications)

# The panes, for Search to find and open (the shell's SettingsPanes): written from the
# list in qml/Main.qml as it is built, so there is one list of them.
file(STRINGS qml/Main.qml pane_lines REGEX "^ *\\{ title: \"[^\"]+\", icon: \"[^\"]+\"")
set(panes_json "[\n")
set(pane_separator "")
foreach(line IN LISTS pane_lines)
    string(REGEX MATCH "title: \"([^\"]+)\"" _ "${line}")
    set(pane_title "${CMAKE_MATCH_1}")
    string(REGEX MATCH "icon: \"([^\"]+)\"" _ "${line}")
    set(pane_icon "${CMAKE_MATCH_1}")
    string(REGEX MATCH "colorName: \"([^\"]+)\"" _ "${line}")
    set(pane_color "${CMAKE_MATCH_1}")
    set(pane_under "")
    if(line MATCHES "under: \"([^\"]+)\"")
        set(pane_under "${CMAKE_MATCH_1}")
    endif()
    string(APPEND panes_json "${pane_separator}    {\"title\": \"${pane_title}\", \"icon\": \"${pane_icon}\", \"color\": \"${pane_color}\", \"under\": \"${pane_under}\"}")
    set(pane_separator ",\n")
endforeach()
string(APPEND panes_json "\n]\n")
file(WRITE ${CMAKE_CURRENT_BINARY_DIR}/settings-panes.json "${panes_json}")
set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS qml/Main.qml)
install(FILES ${CMAKE_CURRENT_BINARY_DIR}/settings-panes.json DESTINATION share/waveos)

waveos_window(waveos-settings)
