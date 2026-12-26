cmake_minimum_required(VERSION 3.21)
project(waveos-stickies VERSION 0.1 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

# The interface is QML on WaveOS.Design, loaded from Qt's QML import path where the design
# stage installed it; nothing links to it. The notes are kept as JSON; a note's text is a
# QTextDocument (Qt GUI).
find_package(Qt6 6.7 REQUIRED COMPONENTS Core Gui DBus Qml Quick QuickControls2 Widgets)
# The window manager draws each note's shadow.
find_package(KF6WindowSystem REQUIRED)
qt_standard_project_setup(REQUIRES 6.7)

qt_add_executable(waveos-stickies
    src/main.cpp
    src/Stickies.cpp
    src/Stickies.h
    # Shared by WaveOS's programs: the system's icons by name.
    ../shared/ThemeIcons.cpp
    ../shared/ThemeIcons.h
)
target_include_directories(waveos-stickies PRIVATE src ../shared)

set_source_files_properties(qml/Look.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
qt_add_qml_module(waveos-stickies
    URI WaveOSStickies
    VERSION 1.0
    DEPENDENCIES
        WaveOS.Design
    SOURCES
        src/StickyText.cpp
        src/StickyText.h
        src/WindowShadow.cpp
        src/WindowShadow.h
    QML_FILES
        qml/Main.qml
        qml/Look.qml
        qml/StickyNote.qml
        qml/AppMenuBar.qml
)

target_link_libraries(waveos-stickies PRIVATE Qt6::Gui Qt6::DBus Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::Widgets KF6::WindowSystem)

install(TARGETS waveos-stickies RUNTIME DESTINATION bin)
install(FILES org.waveos.Stickies.desktop DESTINATION share/applications)
# At login, Stickies comes back if it was open when the session ended (waveos-stickies --login).
install(FILES waveos-stickies-login.desktop DESTINATION /etc/xdg/autostart)
