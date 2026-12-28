cmake_minimum_required(VERSION 3.21)
project(waveos-store VERSION 0.1 LANGUAGES CXX)

include(../../framework/application.cmake)
set(CMAKE_AUTORCC ON)

# The interface is QML on WaveOS.Design, loaded from Qt's QML import path where the design
# stage installed it; nothing links to it. Screenshots and snaps' icons come over the
# network (Qt Network, with a disk cache).
find_package(Qt6 6.7 REQUIRED COMPONENTS Core Gui DBus Network Qml Quick QuickControls2 Widgets)
# Ubuntu's software catalogue (libappstreamqt-dev), and the package manager that installs
# from it (libpackagekitqt6-dev).
find_package(AppStreamQt 1.0 REQUIRED)
find_package(packagekitqt6 REQUIRED)
# Starting an installed app goes through KIO, as the Dock's and Search's do.
find_package(KF6KIO REQUIRED)
find_package(KF6Service REQUIRED)
# The window manager draws the window's shadow.
find_package(KF6WindowSystem REQUIRED)
qt_standard_project_setup(REQUIRES 6.7)

qt_add_executable(waveos-store
    src/main.cpp
    src/Store.cpp
    src/Store.h
    src/Snapd.cpp
    src/Snapd.h
    # Shared by WaveOS's programs: the system's icons by name, and the account signed in.
    ../../framework/ThemeIcons.cpp
    ../../framework/ThemeIcons.h
    ../../framework/accounts/Accounts.cpp
    ../../framework/accounts/Accounts.h
)
target_include_directories(waveos-store PRIVATE src ../../framework ../../framework/accounts)

# The Store's own layout figures are a singleton (Look.qml), and so are its picks of
# apps for the pages (Picks.qml); every colour, font and control comes from WaveOS.Design.
set_source_files_properties(qml/Look.qml qml/Picks.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
qt_add_qml_module(waveos-store
    URI WaveOSStore
    VERSION 1.0
    DEPENDENCIES
        WaveOS.Design
    SOURCES
        ${WAVEOS_WINDOW_SOURCES}
    QML_FILES
        qml/Main.qml
        qml/Look.qml
        qml/Picks.qml
        qml/AppMenuBar.qml
        qml/Sidebar.qml
        qml/Suggestions.qml
        qml/Page.qml
        qml/AppIcon.qml
        qml/GetButton.qml
        qml/AppRow.qml
        qml/AppRowLarge.qml
        qml/AppGrid.qml
        qml/Section.qml
        qml/Hairline.qml
        qml/HeroCard.qml
        qml/StoryCard.qml
        qml/FeatureCard.qml
        qml/Shot.qml
        qml/MoreText.qml
        qml/pages/DiscoverPage.qml
        qml/pages/ThemePage.qml
        qml/pages/CategoriesPage.qml
        qml/pages/ListPage.qml
        qml/pages/UpdatesPage.qml
        qml/pages/SearchPage.qml
        qml/pages/AppPage.qml
)

# The Store's symbols: the sidebar's, the categories', and the few on an app's page,
# WaveOS's own line drawings (symbols/), and the shared ones (shared/symbols).
file(GLOB store_symbols RELATIVE ${CMAKE_CURRENT_SOURCE_DIR} symbols/*.svg ../../framework/symbols/*.svg)
foreach(symbol ${store_symbols})
    get_filename_component(symbol_name ${symbol} NAME)
    set_source_files_properties(${symbol} PROPERTIES QT_RESOURCE_ALIAS ${symbol_name})
endforeach()
qt_add_resources(waveos-store "symbols" PREFIX "/symbols" FILES ${store_symbols})

target_link_libraries(waveos-store PRIVATE
    Qt6::Gui Qt6::DBus Qt6::Network Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::Widgets
    AppStreamQt PK::packagekitqt6 KF6::KIOCore KF6::KIOGui KF6::Service KF6::WindowSystem)

install(TARGETS waveos-store RUNTIME DESTINATION bin)
install(FILES org.waveos.Store.desktop DESTINATION share/applications)

waveos_window(waveos-store)
