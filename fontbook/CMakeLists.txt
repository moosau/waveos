cmake_minimum_required(VERSION 3.21)
project(waveos-fontbook VERSION 1.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

# The interface is QML on WaveOS.Design, loaded from Qt's QML import path. The fonts are
# read with fontconfig (libfontconfig-dev) and FreeType (libfreetype-dev); the add dialog is
# the desktop's (QtQuick.Dialogs).
find_package(Qt6 6.7 REQUIRED COMPONENTS Core Gui DBus Qml Quick QuickControls2 Widgets)
find_package(KF6WindowSystem REQUIRED)
find_package(PkgConfig REQUIRED)
pkg_check_modules(FONTS REQUIRED IMPORTED_TARGET fontconfig freetype2)
qt_standard_project_setup(REQUIRES 6.7)

qt_add_executable(waveos-fontbook
    src/main.cpp
)
target_include_directories(waveos-fontbook PRIVATE src)

set_source_files_properties(qml/Look.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
qt_add_qml_module(waveos-fontbook
    URI WaveOSFontBook
    VERSION 1.0
    DEPENDENCIES
        WaveOS.Design
    SOURCES
        src/FontLibrary.cpp
        src/FontLibrary.h
        src/WindowShadow.cpp
        src/WindowShadow.h
    QML_FILES
        qml/Main.qml
        qml/Look.qml
        qml/AppMenuBar.qml
        qml/FontSidebar.qml
        qml/FontToolbar.qml
        qml/FontGrid.qml
        qml/FontSamples.qml
        qml/FontList.qml
        qml/FamilyMenu.qml
        qml/PreviewPane.qml
        qml/ValidationSheet.qml
        qml/InstallWindow.qml
    RESOURCES
        icons/grid.svg
        icons/strips.svg
        icons/list.svg
        icons/info.svg
        icons/filter.svg
        icons/plus.svg
        icons/minus.svg
        icons/allfonts.svg
        icons/myfonts.svg
        icons/collection.svg
        icons/smart.svg
        icons/language.svg
        icons/back.svg
        icons/sidebar.svg
)

target_link_libraries(waveos-fontbook PRIVATE
    Qt6::Gui Qt6::DBus Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::Widgets KF6::WindowSystem PkgConfig::FONTS)

install(TARGETS waveos-fontbook RUNTIME DESTINATION bin)
install(FILES org.waveos.FontBook.desktop DESTINATION share/applications)
