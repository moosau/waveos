cmake_minimum_required(VERSION 3.21)
project(waveos-shell VERSION 0.1 LANGUAGES C CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

find_package(Qt6 6.8 REQUIRED COMPONENTS Core Concurrent Gui DBus Multimedia Network Qml Quick QuickControls2 WaylandClient)
# Tells when the keyboard and pointer have been left alone, for the screen saver.
find_package(KF6IdleTime REQUIRED)
find_package(KF6GlobalAccel REQUIRED)
find_package(KF6Config REQUIRED)
# The notification server: apps' launcher entries, for their names and icons, and the
# window manager's activation tokens, for an app's window brought forward by a click.
find_package(KF6Service REQUIRED)
find_package(KF6CoreAddons REQUIRED)
find_package(KF6WindowSystem REQUIRED)
qt_standard_project_setup(REQUIRES 6.8)

qt_add_executable(waveos-shell
    src/main.cpp
    src/Machine.cpp
    src/Machine.h
    src/WallpaperKeeper.cpp
    src/WallpaperKeeper.h
    src/Search.cpp
    src/Search.h
    src/Screenshot.cpp
    src/Screenshot.h
    src/ScreenRecorder.cpp
    src/ScreenRecorder.h
    src/InputSources.cpp
    src/InputSources.h
    src/Struts.cpp
    src/Struts.h
    src/Brightness.cpp
    src/Brightness.h
    src/Clipboard.cpp
    src/Clipboard.h
    src/Files.cpp
    src/Files.h
    src/FrontWindow.cpp
    src/FrontWindow.h
    src/StoreUpdates.cpp
    src/StoreUpdates.h
    src/CrashNotice.cpp
    src/CrashNotice.h
    src/Notifications.cpp
    src/Notifications.h
    src/DockStore.cpp
    src/DockStore.h
    src/Leaving.cpp
    src/Leaving.h
    src/WindowPictures.cpp
    src/WindowPictures.h
    src/ShellPrefs.cpp
    src/ShellPrefs.h
    src/Usage.cpp
    src/Usage.h
    src/StatusNotifier.cpp
    src/StatusNotifier.h
    src/Bluetooth.cpp
    src/Bluetooth.h
    src/SystemControls.cpp
    src/SystemControls.h
    # Shared by WaveOS's programs.
    ../../framework/ThemeIcons.cpp
    ../../framework/ThemeIcons.h
    ../../framework/wallpaper/Wallpapers.cpp
    ../../framework/wallpaper/Wallpapers.h
    ../../framework/network/Network.cpp
    ../../framework/network/Network.h
    ../../framework/appearance/Appearance.cpp
    ../../framework/appearance/Appearance.h
    ../../framework/power/Battery.cpp
    ../../framework/power/Battery.h
    ../../framework/media/NowPlaying.cpp
    ../../framework/media/NowPlaying.h
    ../../framework/updates/Updates.cpp
    ../../framework/updates/Updates.h
)
target_include_directories(waveos-shell PRIVATE src ../../framework ../../framework/appearance ../../framework/wallpaper ../../framework/network ../../framework/power ../../framework/media ../../framework/audio ../../framework/updates)

# The interface. It draws with the design system, the WaveOS.Design QML module (built and
# installed by the design stage first): its controls, its tokens, and the glass's blur.
# Look.qml keeps what is the shell's own: the measures of its panels, and the looks of
# what the design system has no design for (Control Center, Search, the screenshot bar).
set_source_files_properties(qml/Look.qml qml/ControlMetrics.qml qml/WidgetMetrics.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
set_source_files_properties(qml/ShellState.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
# The weather for the Weather widgets, one for the whole shell (WeatherFeed.qml).
set_source_files_properties(qml/WeatherFeed.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
# WaveOS's mark, which Settings draws too.
set_source_files_properties(../../framework/brand/WaveOSMark.qml PROPERTIES QT_RESOURCE_ALIAS WaveOSMark.qml)
# The video wallpaper's player, the login and lock screens' own.
set_source_files_properties(../../system/login/interface/components/Film.qml PROPERTIES QT_RESOURCE_ALIAS Film.qml)
qt_add_qml_module(waveos-shell
    URI WaveOSShell
    VERSION 1.0
    SOURCES
        src/AppMenu.cpp
        src/AppMenu.h
        src/Idle.cpp
        src/Idle.h
        src/Apps.cpp
        src/Apps.h
        src/ControlLayout.cpp
        src/ControlLayout.h
        src/WidgetLayout.cpp
        src/WidgetLayout.h
        src/WidgetData.cpp
        src/WidgetData.h
        src/Calculator.cpp
        src/Calculator.h
        src/SettingsPanes.cpp
        src/SettingsPanes.h
    QML_FILES
        qml/Look.qml
        qml/ControlMetrics.qml
        qml/WidgetMetrics.qml
        qml/Glass.qml
        qml/MenuBar.qml
        qml/ApplicationMenus.qml
        qml/StatusItems.qml
        qml/ScreenSaver.qml
        ../../system/login/interface/components/Film.qml
        qml/AboutMachine.qml
        qml/SearchGlyph.qml
        qml/SearchGlass.qml
        qml/SearchModes.qml
        qml/Search.qml
        qml/SearchViews.qml
        qml/SearchChips.qml
        qml/SearchRowMark.qml
        qml/SearchCopyRow.qml
        qml/SearchFileCell.qml
        qml/SearchResultRow.qml
        qml/SearchAppRow.qml
        qml/SearchAppCell.qml
        qml/SearchPicture.qml
        qml/SearchFilePicture.qml
        qml/SearchCopyPicture.qml
        qml/ScreenshotBar.qml
        qml/ScreenshotOverlay.qml
        qml/ScreenshotThumbnail.qml
        qml/ScreenshotCountdown.qml
        qml/ScreenshotPointer.qml
        qml/UpdateDialog.qml
        qml/LeaveDialog.qml
        qml/PowerSign.qml
        qml/Windows.qml
        qml/BarItem.qml
        qml/StatusIcon.qml
        qml/DropMenu.qml
        qml/DropMenuItem.qml
        qml/DropMenuSeparator.qml
        qml/DropMenuHeader.qml
        qml/HelpSearch.qml
        qml/AboutDialog.qml
        qml/Sign.qml
        qml/NetworkMenu.qml
        qml/NetworkItem.qml
        qml/StatusMenuText.qml
        qml/BatteryMenu.qml
        qml/JoinDialog.qml
        qml/ForceQuit.qml
        qml/Alert.qml
        qml/AlertMark.qml
        ../../framework/brand/WaveOSMark.qml
        qml/AppIcon.qml
        qml/ControlCenter.qml
        qml/ControlTiles.qml
        qml/ControlGrid.js
        qml/ControlTile.qml
        qml/ControlToggle.qml
        qml/ControlGlyph.qml
        qml/ControlGallery.qml
        qml/ControlDetail.qml
        qml/NotificationCenter.qml
        qml/NotificationBanners.qml
        qml/NotificationCard.qml
        qml/NotificationList.qml
        qml/ShellState.qml
        qml/Dock.qml
        qml/DockPlate.qml
        qml/DockMenus.qml
        qml/DockItem.qml
        qml/DockLabel.qml
        qml/DockStack.qml
        qml/DockStackIcon.qml
        qml/DockZoom.js
        qml/HandedOver.js
        qml/SearchResults.js
        qml/DesktopWidgets.qml
        qml/GalleryIntro.qml
        qml/WidgetOffer.qml
        qml/WidgetBoard.qml
        qml/WidgetGallery.qml
        qml/WidgetPlate.qml
        qml/ClockWidget.qml
        qml/CalendarWidget.qml
        qml/DateWidget.qml
        qml/DigitalClockWidget.qml
        qml/CalendarCell.qml
        qml/WidgetCatalog.js
        qml/WidgetFace.qml
        qml/WidgetSizeItem.qml
        qml/MiniClock.qml
        qml/WorldClockWidget.qml
        qml/BatteriesWidget.qml
        qml/PhotosWidget.qml
        qml/WeatherWidget.qml
        qml/WeatherFeed.qml
        qml/WidgetEditor.qml
        qml/WidgetCarrier.qml
)

# The symbols Control Center and Search draw (shared/symbols).
file(GLOB waveos_symbols RELATIVE ${CMAKE_CURRENT_SOURCE_DIR} ../../framework/symbols/*.svg)
foreach(symbol ${waveos_symbols})
    get_filename_component(symbol_name ${symbol} NAME)
    set_source_files_properties(${symbol} PROPERTIES QT_RESOURCE_ALIAS ${symbol_name})
endforeach()
qt_add_resources(waveos-shell "symbols" PREFIX "/symbols" FILES ${waveos_symbols})

target_link_libraries(waveos-shell PRIVATE KF6::ConfigCore KF6::CoreAddons KF6::Service KF6::WindowSystem Qt6::Gui Qt6::Concurrent Qt6::DBus Qt6::Multimedia Qt6::Network KF6::IdleTime KF6::GlobalAccel Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::WaylandClient)

# Screen recording: the window manager's own screencast protocol, which hands out a PipeWire
# stream of any part of the screen to a program its launcher entry lets have it
# (waveos-shell.desktop). The protocol's description comes with plasma-wayland-protocols.
find_file(ZKDE_SCREENCAST_XML zkde-screencast-unstable-v1.xml
    PATHS /usr/share/plasma-wayland-protocols /usr/local/share/plasma-wayland-protocols REQUIRED)
qt6_generate_wayland_protocol_client_sources(waveos-shell FILES ${ZKDE_SCREENCAST_XML})

install(TARGETS waveos-shell RUNTIME DESTINATION bin)

# The clipboard watcher (clipboard/), for the clipboard history: plain C on
# libwayland-client, with the ext-data-control protocol's code made from its description
# in wayland-protocols.
find_package(PkgConfig REQUIRED)
pkg_check_modules(WAYLAND_CLIENT REQUIRED IMPORTED_TARGET wayland-client)
pkg_get_variable(WAYLAND_PROTOCOLS_DIR wayland-protocols pkgdatadir)
find_program(WAYLAND_SCANNER wayland-scanner REQUIRED)
set(data_control_xml ${WAYLAND_PROTOCOLS_DIR}/staging/ext-data-control/ext-data-control-v1.xml)
add_custom_command(
    OUTPUT ext-data-control-v1-client-protocol.h ext-data-control-v1-protocol.c
    COMMAND ${WAYLAND_SCANNER} client-header ${data_control_xml} ext-data-control-v1-client-protocol.h
    COMMAND ${WAYLAND_SCANNER} private-code ${data_control_xml} ext-data-control-v1-protocol.c
    DEPENDS ${data_control_xml})
add_executable(waveos-clipboard clipboard/waveos-clipboard.c
    ${CMAKE_CURRENT_BINARY_DIR}/ext-data-control-v1-protocol.c
    ${CMAKE_CURRENT_BINARY_DIR}/ext-data-control-v1-client-protocol.h)
target_include_directories(waveos-clipboard PRIVATE ${CMAKE_CURRENT_BINARY_DIR})
target_link_libraries(waveos-clipboard PRIVATE PkgConfig::WAYLAND_CLIENT)
install(TARGETS waveos-clipboard RUNTIME DESTINATION libexec)
install(FILES waveos-shell.desktop DESTINATION share/applications)

# What looks for files by name or contents for Search, given the words where no other account
# can read them.
find_package(KF6Baloo REQUIRED)
qt_add_executable(waveos-find-files src/find-files.cpp)
target_link_libraries(waveos-find-files PRIVATE KF6::Baloo Qt6::Core)
install(TARGETS waveos-find-files RUNTIME DESTINATION libexec)

# Starts the shell for the session, and again if it stops (see install.sh).
install(PROGRAMS ../../core/session/plasma/waveos-shell-keeper DESTINATION libexec)
# Makes a video wallpaper one this computer plays smoothly.
install(PROGRAMS film/waveos-film DESTINATION libexec)
