cmake_minimum_required(VERSION 3.21)
project(waveos-music VERSION 0.1 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

# The interface is QML on WaveOS.Design, loaded from Qt's QML import path where the design
# stage installed it. Songs play through Qt Multimedia; the library is kept with Qt SQL
# (SQLite); MPRIS is spoken with Qt D-Bus. Tags are read here (src/Tags.cpp), with no library.
find_package(Qt6 6.7 REQUIRED COMPONENTS Core Gui DBus Multimedia Qml Quick QuickControls2 Sql Widgets)
# The window manager draws the window's shadow.
find_package(KF6WindowSystem REQUIRED)
qt_standard_project_setup(REQUIRES 6.7)

qt_add_executable(waveos-music
    src/main.cpp
    src/Tags.cpp
    src/Tags.h
    src/Player.cpp
    src/Player.h
    src/Mpris.cpp
    src/Mpris.h
    # Shared by WaveOS's programs: the system's icons by name.
    ../shared/ThemeIcons.cpp
    ../shared/ThemeIcons.h
)
target_include_directories(waveos-music PRIVATE src ../shared)

set_source_files_properties(qml/Look.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
qt_add_qml_module(waveos-music
    URI WaveOSMusic
    VERSION 1.0
    DEPENDENCIES
        WaveOS.Design
    SOURCES
        src/Library.cpp
        src/Library.h
        src/SongModel.cpp
        src/SongModel.h
        src/WindowShadow.cpp
        src/WindowShadow.h
    QML_FILES
        qml/Main.qml
        qml/Look.qml
        qml/AppMenuBar.qml
        qml/Sidebar.qml
        qml/PlayerBar.qml
        qml/SidePanel.qml
        qml/Artwork.qml
        qml/BigButton.qml
        qml/AlbumGrid.qml
        qml/AlbumPage.qml
        qml/SongRow.qml
        qml/SongTable.qml
        qml/SplitPage.qml
        qml/PlaylistsPage.qml
        qml/PlaylistPage.qml
        qml/SearchPage.qml
        qml/SettingsWindow.qml
)

# Music's symbols: its own line drawings (symbols/), and the shared ones (shared/symbols).
file(GLOB music_symbols RELATIVE ${CMAKE_CURRENT_SOURCE_DIR} symbols/*.svg ../shared/symbols/*.svg)
foreach(symbol ${music_symbols})
    get_filename_component(symbol_name ${symbol} NAME)
    set_source_files_properties(${symbol} PROPERTIES QT_RESOURCE_ALIAS ${symbol_name})
endforeach()
qt_add_resources(waveos-music "symbols" PREFIX "/symbols" FILES ${music_symbols})

target_link_libraries(waveos-music PRIVATE
    Qt6::Gui Qt6::DBus Qt6::Multimedia Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::Sql Qt6::Widgets
    KF6::WindowSystem)

install(TARGETS waveos-music RUNTIME DESTINATION bin)
install(FILES org.waveos.Music.desktop DESTINATION share/applications)
