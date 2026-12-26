cmake_minimum_required(VERSION 3.21)
project(waveos-contacts VERSION 0.1 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

# The interface is QML on WaveOS.Design; the cards are those of Evolution Data Server's
# address books, reached through shared/pim (loaded at run time). The window manager draws
# the window's shadow (KWindowSystem).
find_package(Qt6 6.7 REQUIRED COMPONENTS Core Gui DBus Qml Quick QuickControls2 Widgets)
find_package(KF6WindowSystem REQUIRED)
qt_standard_project_setup(REQUIRES 6.7)

include(${CMAKE_CURRENT_SOURCE_DIR}/../shared/pim/pim.cmake)

qt_add_executable(waveos-contacts
    src/main.cpp
    ../shared/ThemeIcons.cpp
    ../shared/ThemeIcons.h
)
target_include_directories(waveos-contacts PRIVATE src ../shared)
waveos_pim(waveos-contacts)

set_source_files_properties(qml/Look.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
qt_add_qml_module(waveos-contacts
    URI WaveOSContacts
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
        qml/AppMenuBar.qml
        qml/Sidebar.qml
        qml/ContactCard.qml
        qml/CardEditor.qml
        qml/FieldGroup.qml
        qml/Avatar.qml
)

file(GLOB contacts_symbols RELATIVE ${CMAKE_CURRENT_SOURCE_DIR} symbols/*.svg ../shared/symbols/*.svg)
foreach(symbol ${contacts_symbols})
    get_filename_component(symbol_name ${symbol} NAME)
    set_source_files_properties(${symbol} PROPERTIES QT_RESOURCE_ALIAS ${symbol_name})
endforeach()
qt_add_resources(waveos-contacts "symbols" PREFIX "/symbols" FILES ${contacts_symbols})

target_link_libraries(waveos-contacts PRIVATE
    Qt6::Gui Qt6::DBus Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::Widgets KF6::WindowSystem)

install(TARGETS waveos-contacts RUNTIME DESTINATION bin)
install(FILES org.waveos.Contacts.desktop DESTINATION share/applications)
