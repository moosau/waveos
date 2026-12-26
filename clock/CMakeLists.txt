cmake_minimum_required(VERSION 3.21)
project(waveos-clock VERSION 0.1 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

# The interface is QML on WaveOS.Design, loaded from Qt's QML import path where the design
# stage installed it; nothing links to it. The cities are the time zone database's; the
# alarms and timers go off through the user manager (systemd) and ring through the
# desktop's notification server, on the session bus (Qt D-Bus).
find_package(Qt6 6.7 REQUIRED COMPONENTS Core Gui DBus Qml Quick QuickControls2 Widgets)
# The window manager draws the window's shadow.
find_package(KF6WindowSystem REQUIRED)
qt_standard_project_setup(REQUIRES 6.7)

qt_add_executable(waveos-clock
    src/main.cpp
    src/Cities.cpp
    src/Cities.h
    src/Alarms.cpp
    src/Alarms.h
    src/Timers.cpp
    src/Timers.h
    src/Schedule.cpp
    src/Schedule.h
    src/Ringer.cpp
    src/Ringer.h
    # Shared by WaveOS's programs: the system's icons by name.
    ../shared/ThemeIcons.cpp
    ../shared/ThemeIcons.h
)
target_include_directories(waveos-clock PRIVATE src ../shared)

# The one symbol it has, shared with the other apps.
set_source_files_properties(../shared/symbols/plus.svg PROPERTIES QT_RESOURCE_ALIAS plus.svg)
qt_add_resources(waveos-clock "symbols" PREFIX "/symbols" FILES ../shared/symbols/plus.svg)

# The Clock's own layout figures are a singleton (Look.qml); every colour, font and control
# comes from WaveOS.Design.
set_source_files_properties(qml/Look.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
qt_add_qml_module(waveos-clock
    URI WaveOSClock
    VERSION 1.0
    DEPENDENCIES
        WaveOS.Design
    SOURCES
        src/WindowShadow.cpp
        src/WindowShadow.h
    QML_FILES
        qml/Main.qml
        qml/Look.qml
        qml/AppMenuBar.qml
        qml/ClockFace.qml
        qml/WorldClockPage.qml
        qml/WorldMap.qml
        qml/CityCard.qml
        qml/CityPicker.qml
        qml/AlarmsPage.qml
        qml/AlarmEditor.qml
        qml/TimePicker.qml
        qml/StopwatchPage.qml
        qml/TimersPage.qml
        qml/TimerCard.qml
        qml/RoundButton.qml
        qml/land.js
)

target_link_libraries(waveos-clock PRIVATE
    Qt6::Gui Qt6::DBus Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::Widgets KF6::WindowSystem)

install(TARGETS waveos-clock RUNTIME DESTINATION bin)
install(FILES org.waveos.Clock.desktop DESTINATION share/applications)
