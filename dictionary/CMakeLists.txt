cmake_minimum_required(VERSION 3.21)
project(waveos-dictionary VERSION 1.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

# The interface is QML on WaveOS.Design, loaded from Qt's QML import path. The words come
# from the system's word list (/usr/share/dict, wamerican), the entries from Wikimedia over
# QML's own XMLHttpRequest.
find_package(Qt6 6.7 REQUIRED COMPONENTS Core Gui DBus Qml Quick QuickControls2 Widgets)
find_package(KF6WindowSystem REQUIRED)
qt_standard_project_setup(REQUIRES 6.7)

qt_add_executable(waveos-dictionary
    src/main.cpp
)
target_include_directories(waveos-dictionary PRIVATE src)

set_source_files_properties(qml/Look.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
qt_add_qml_module(waveos-dictionary
    URI WaveOSDictionary
    VERSION 1.0
    DEPENDENCIES
        WaveOS.Design
    SOURCES
        src/WordList.cpp
        src/WordList.h
        src/WindowShadow.cpp
        src/WindowShadow.h
    QML_FILES
        qml/Main.qml
        qml/Look.qml
        qml/AppMenuBar.qml
        qml/EntryView.qml
        qml/lookup.js
    RESOURCES
        icons/sidebar.svg
)

target_link_libraries(waveos-dictionary PRIVATE
    Qt6::Gui Qt6::DBus Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::Widgets KF6::WindowSystem)

install(TARGETS waveos-dictionary RUNTIME DESTINATION bin)
install(FILES org.waveos.Dictionary.desktop DESTINATION share/applications)
