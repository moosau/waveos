cmake_minimum_required(VERSION 3.21)
project(waveos-weather VERSION 1.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

# The interface is QML on WaveOS.Design, which is loaded from Qt's QML import path, where the
# design stage installed it; nothing links to it. Where the computer is comes from GeoClue
# through QtPositioning's QML (qml6-module-qtpositioning), the forecasts from Open-Meteo over
# QML's own XMLHttpRequest. Whether Location Services is on is read from D-Bus.
find_package(Qt6 6.7 REQUIRED COMPONENTS Core Gui DBus Qml Quick QuickControls2 Widgets)
# The window manager draws the window's shadow.
find_package(KF6WindowSystem REQUIRED)
qt_standard_project_setup(REQUIRES 6.7)

qt_add_executable(waveos-weather
    src/main.cpp
)
target_include_directories(waveos-weather PRIVATE src)

# Weather's own layout figures are a singleton; every control comes from WaveOS.Design.
set_source_files_properties(qml/Look.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
qt_add_qml_module(waveos-weather
    URI WaveOSWeather
    VERSION 1.0
    DEPENDENCIES
        WaveOS.Design
    SOURCES
        src/WeatherStore.cpp
        src/WeatherStore.h
        src/WindowShadow.cpp
        src/WindowShadow.h
    QML_FILES
        qml/Main.qml
        qml/Look.qml
        qml/AppMenuBar.qml
        qml/forecast.js
        qml/Sky.qml
        qml/Sidebar.qml
        qml/PlaceCard.qml
        qml/ForecastView.qml
        qml/Tile.qml
        qml/HourlyTile.qml
        qml/DailyTile.qml
        qml/ValueTile.qml
        qml/AirQualityTile.qml
        qml/SunTile.qml
        qml/WindTile.qml
        qml/MoonTile.qml
        qml/WeatherIcon.qml
    RESOURCES
        icons/sun.svg
        icons/moon.svg
        icons/cloud.svg
        icons/cloud-sun.svg
        icons/cloud-moon.svg
        icons/cloud-rain.svg
        icons/cloud-heavyrain.svg
        icons/cloud-drizzle.svg
        icons/cloud-snow.svg
        icons/cloud-sleet.svg
        icons/cloud-bolt.svg
        icons/fog.svg
        icons/sunrise.svg
        icons/sunset.svg
        icons/symbol-clock.svg
        icons/symbol-calendar.svg
        icons/symbol-sun.svg
        icons/symbol-sunrise.svg
        icons/symbol-wind.svg
        icons/symbol-drop.svg
        icons/symbol-thermometer.svg
        icons/symbol-humidity.svg
        icons/symbol-eye.svg
        icons/symbol-gauge.svg
        icons/symbol-aqi.svg
        icons/symbol-location.svg
        icons/symbol-sidebar.svg
        icons/symbol-plus.svg
        icons/symbol-list.svg
)

target_link_libraries(waveos-weather PRIVATE
    Qt6::Gui Qt6::DBus Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::Widgets KF6::WindowSystem)

install(TARGETS waveos-weather RUNTIME DESTINATION bin)
install(FILES org.waveos.Weather.desktop DESTINATION share/applications)
