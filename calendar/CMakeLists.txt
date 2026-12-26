cmake_minimum_required(VERSION 3.21)
project(waveos-calendar VERSION 0.1 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

# The interface is QML on WaveOS.Design, loaded from Qt's QML import path where the design
# stage installed it. The calendars are Evolution Data Server's, reached through
# shared/pim (loaded at run time); the holidays are KF6 Holidays' (the same). The window
# manager draws the window's shadow (KWindowSystem).
find_package(Qt6 6.7 REQUIRED COMPONENTS Core Gui DBus Qml Quick QuickControls2 Widgets)
find_package(KF6WindowSystem REQUIRED)
qt_standard_project_setup(REQUIRES 6.7)

include(${CMAKE_CURRENT_SOURCE_DIR}/../shared/pim/pim.cmake)

qt_add_executable(waveos-calendar
    src/main.cpp
    ../shared/ThemeIcons.cpp
    ../shared/ThemeIcons.h
)
target_include_directories(waveos-calendar PRIVATE src ../shared)
waveos_pim(waveos-calendar)

set_source_files_properties(qml/Look.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
qt_add_qml_module(waveos-calendar
    URI WaveOSCalendar
    VERSION 1.0
    DEPENDENCIES
        WaveOS.Design
    SOURCES
        src/WindowShadow.cpp
        src/WindowShadow.h
        ${PIM_QML_SOURCES}
    QML_FILES
        qml/Main.qml
        qml/Look.qml
        qml/Dates.js
        qml/AppMenuBar.qml
        qml/Sidebar.qml
        qml/CalendarRow.qml
        qml/MiniMonth.qml
        qml/DaysView.qml
        qml/EventBlock.qml
        qml/MonthView.qml
        qml/YearView.qml
        qml/EventPopover.qml
        qml/InspectorRow.qml
        qml/SearchResults.qml
        qml/CalendarSheet.qml
)

# Calendar's symbols, WaveOS's own line drawings (symbols/), and the shared ones.
file(GLOB calendar_symbols RELATIVE ${CMAKE_CURRENT_SOURCE_DIR} symbols/*.svg ../shared/symbols/*.svg)
foreach(symbol ${calendar_symbols})
    get_filename_component(symbol_name ${symbol} NAME)
    set_source_files_properties(${symbol} PROPERTIES QT_RESOURCE_ALIAS ${symbol_name})
endforeach()
qt_add_resources(waveos-calendar "symbols" PREFIX "/symbols" FILES ${calendar_symbols})

target_link_libraries(waveos-calendar PRIVATE
    Qt6::Gui Qt6::DBus Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::Widgets KF6::WindowSystem)

# The agent that tells of events and reminders when they are due, the app open or not.
qt_add_executable(waveos-calendar-agent
    src/agent.cpp
    ../shared/pim/PimCalendar.cpp
    ../shared/pim/PimCalendar.h
    ../shared/pim/PimContacts.cpp
    ../shared/pim/PimContacts.h
    ../shared/pim/PimSources.cpp
    ../shared/pim/PimSources.h
)
waveos_pim(waveos-calendar-agent)
target_link_libraries(waveos-calendar-agent PRIVATE Qt6::Core Qt6::Gui Qt6::DBus Qt6::Qml)

install(TARGETS waveos-calendar waveos-calendar-agent RUNTIME DESTINATION bin)
install(FILES org.waveos.Calendar.desktop DESTINATION share/applications)
install(FILES waveos-calendar-agent.desktop DESTINATION /etc/xdg/autostart)
