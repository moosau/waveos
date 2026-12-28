cmake_minimum_required(VERSION 3.21)
project(waveos-files VERSION 0.1 LANGUAGES CXX)

include(../../framework/application.cmake)
set(CMAKE_AUTORCC ON)

# The interface is QML on WaveOS.Design, which is loaded from Qt's QML import path, where the
# design stage installed it; nothing links to it.
find_package(Qt6 6.5 REQUIRED COMPONENTS Core Gui DBus Qml Quick QuickControls2 Widgets)
# Folders, files and everything done to them go through KIO, so that the trash, network
# shares, mounted disks and search are folders like any other. KIOFileWidgets has the
# places (disks, network) the sidebar lists; KIOWidgets the dialogs a copy asks with.
find_package(KF6KIO REQUIRED)
find_package(KF6CoreAddons REQUIRED)
find_package(KF6Service REQUIRED)
find_package(KF6Config REQUIRED)
# The window manager draws the window's shadow; this is how it is asked to.
find_package(KF6WindowSystem REQUIRED)
qt_standard_project_setup(REQUIRES 6.5)

qt_add_executable(waveos-files
    src/main.cpp
    src/Files.cpp
    src/Files.h
    src/Icons.cpp
    src/Icons.h
    src/Format.h
    icons/icons.qrc
)
target_include_directories(waveos-files PRIVATE src)

# Files's own layout figures are a singleton; every colour, font and control comes from
# WaveOS.Design.
set_source_files_properties(qml/Look.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
qt_add_qml_module(waveos-files
    URI WaveOSFiles
    VERSION 1.0
    DEPENDENCIES
        WaveOS.Design
    SOURCES
        src/FolderModel.cpp
        src/FolderModel.h
        src/FileOps.cpp
        src/FileOps.h
        src/Places.cpp
        src/Places.h
        ${WAVEOS_WINDOW_SOURCES}
    QML_FILES
        qml/FilesPreferences.qml
        qml/FileBrowser.qml
        qml/FilesWindow.qml
        qml/DestinationSheet.qml
        qml/Navigation.js
        qml/FilesWorkspace.qml
        qml/Look.qml
        qml/Sidebar.qml
        qml/SidebarRow.qml
        qml/FilesToolbar.qml
        qml/FilesTabBar.qml
        qml/IconView.qml
        qml/ListMode.qml
        qml/ColumnMode.qml
        qml/FileName.qml
        qml/RenameField.qml
        qml/FilesMenu.qml
        qml/FilesMenuItem.qml
        qml/FilesMenuSeparator.qml
        qml/TagMenu.qml
        qml/ItemMenu.qml
        qml/AppMenuBar.qml
        qml/InfoSheet.qml
        qml/FilesPanel.qml
        qml/ViewOptions.qml
        qml/GroupHeader.qml
        qml/RubberBand.qml
        qml/StatusBar.qml
        qml/PathBar.qml
        qml/CapsuleGlass.qml
        qml/ToolbarCapsule.qml
        qml/FilesToolButton.qml
        qml/FilePreview.qml
        qml/QuickLook.qml
        qml/GalleryMode.qml
)

target_link_libraries(waveos-files PRIVATE
    Qt6::Gui Qt6::DBus Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::Widgets
    KF6::KIOCore KF6::KIOGui KF6::KIOWidgets KF6::KIOFileWidgets
    KF6::CoreAddons KF6::Service KF6::ConfigCore KF6::WindowSystem)

install(TARGETS waveos-files RUNTIME DESTINATION bin)
install(FILES org.waveos.Files.desktop DESTINATION share/applications)
# Other programs' "Show in Folder" (org.freedesktop.FileManager1) starts Files.
install(FILES org.waveos.Files.FileManager1.service DESTINATION share/dbus-1/services)

waveos_window(waveos-files)
