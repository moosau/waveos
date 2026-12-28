cmake_minimum_required(VERSION 3.21)
project(waveos-photos VERSION 0.1 LANGUAGES CXX)

include(../../framework/application.cmake)

# The interface is QML on WaveOS.Design, loaded from Qt's QML import path where the design
# stage installed it; nothing links to it. The library is kept with Qt SQL (SQLite); videos
# play with Qt Multimedia's QML types, which need nothing linked.
find_package(Qt6 6.7 REQUIRED COMPONENTS Core Gui DBus Qml Quick QuickControls2 Sql Widgets)
# A video's thumbnail is a frame of it, from the desktop's thumbnailers, through KIO.
find_package(KF6KIO REQUIRED)
# The window manager draws the window's shadow.
find_package(KF6WindowSystem REQUIRED)
qt_standard_project_setup(REQUIRES 6.7)

qt_add_executable(waveos-photos
    src/main.cpp
    src/Exif.cpp
    src/Exif.h
    src/Render.cpp
    src/Render.h
    src/Thumbnails.cpp
    src/Thumbnails.h
    src/Editor.cpp
    src/Editor.h
    # Shared by WaveOS's programs: the system's icons by name.
    ../../framework/ThemeIcons.cpp
    ../../framework/ThemeIcons.h
)
target_include_directories(waveos-photos PRIVATE src ../../framework)

# Photos' own layout figures are a singleton (Look.qml); every colour, font and control comes
# from WaveOS.Design.
set_source_files_properties(qml/Look.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
qt_add_qml_module(waveos-photos
    URI WaveOSPhotos
    VERSION 1.0
    DEPENDENCIES
        WaveOS.Design
    SOURCES
        src/Library.cpp
        src/Library.h
        src/PhotoModel.cpp
        src/PhotoModel.h
        ${WAVEOS_WINDOW_SOURCES}
    QML_FILES
        qml/Main.qml
        qml/PhotoToolbar.qml
        qml/Look.qml
        qml/AppMenuBar.qml
        qml/Sidebar.qml
        qml/PhotoGrid.qml
        qml/GroupsView.qml
        qml/Viewer.qml
        qml/InfoPanel.qml
        qml/EditView.qml
        qml/AdjustRow.qml
        qml/CropFrame.qml
        qml/Slideshow.qml
        qml/SettingsWindow.qml
        qml/TitleBlock.qml
)

# Photos' symbols: its own line drawings (symbols/), and the shared ones (shared/symbols).
file(GLOB photos_symbols RELATIVE ${CMAKE_CURRENT_SOURCE_DIR} symbols/*.svg ../../framework/symbols/*.svg)
foreach(symbol ${photos_symbols})
    get_filename_component(symbol_name ${symbol} NAME)
    set_source_files_properties(${symbol} PROPERTIES QT_RESOURCE_ALIAS ${symbol_name})
endforeach()
qt_add_resources(waveos-photos "symbols" PREFIX "/symbols" FILES ${photos_symbols})

target_link_libraries(waveos-photos PRIVATE
    Qt6::Gui Qt6::DBus Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::Sql Qt6::Widgets
    KF6::KIOCore KF6::KIOGui KF6::WindowSystem)

install(TARGETS waveos-photos RUNTIME DESTINATION bin)
install(FILES org.waveos.Photos.desktop DESTINATION share/applications)

waveos_window(waveos-photos)
