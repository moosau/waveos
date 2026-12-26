cmake_minimum_required(VERSION 3.21)
project(waveos-notes VERSION 0.1 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

# The interface is QML on WaveOS.Design, loaded from Qt's QML import path where the design
# stage installed it; nothing links to it. The notes are kept in SQLite (Qt SQL); a note is
# a QTextDocument, written to PDF with Qt's own PDF writer (Qt GUI).
find_package(Qt6 6.7 REQUIRED COMPONENTS Core Gui DBus Qml Quick QuickControls2 Sql Widgets)
# The window manager draws the window's shadow.
find_package(KF6WindowSystem REQUIRED)
qt_standard_project_setup(REQUIRES 6.7)

qt_add_executable(waveos-notes
    src/main.cpp
    src/Store.cpp
    src/Store.h
    # Shared by WaveOS's programs: the system's icons by name.
    ../shared/ThemeIcons.cpp
    ../shared/ThemeIcons.h
)
target_include_directories(waveos-notes PRIVATE src ../shared)

# Notes' own layout figures are a singleton (Look.qml); every colour, font and control
# comes from WaveOS.Design.
set_source_files_properties(qml/Look.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
qt_add_qml_module(waveos-notes
    URI WaveOSNotes
    VERSION 1.0
    DEPENDENCIES
        WaveOS.Design
    SOURCES
        src/NoteDocument.cpp
        src/NoteDocument.h
        src/WindowShadow.cpp
        src/WindowShadow.h
    QML_FILES
        qml/Main.qml
        qml/Look.qml
        qml/AppMenuBar.qml
        qml/Sidebar.qml
        qml/NoteList.qml
        qml/Editor.qml
        qml/FormatPopover.qml
        qml/LinkSheet.qml
        qml/BarButton.qml
)

# Notes' symbols, WaveOS's own line drawings (symbols/), and the shared ones.
file(GLOB notes_symbols RELATIVE ${CMAKE_CURRENT_SOURCE_DIR} symbols/*.svg ../shared/symbols/share.svg ../shared/symbols/sidebar.svg)
foreach(symbol ${notes_symbols})
    get_filename_component(symbol_name ${symbol} NAME)
    set_source_files_properties(${symbol} PROPERTIES QT_RESOURCE_ALIAS ${symbol_name})
endforeach()
qt_add_resources(waveos-notes "symbols" PREFIX "/symbols" FILES ${notes_symbols})

target_link_libraries(waveos-notes PRIVATE
    Qt6::Gui Qt6::DBus Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::Sql Qt6::Widgets KF6::WindowSystem)

install(TARGETS waveos-notes RUNTIME DESTINATION bin)
install(FILES org.waveos.Notes.desktop DESTINATION share/applications)
