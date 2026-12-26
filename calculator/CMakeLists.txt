cmake_minimum_required(VERSION 3.21)
project(waveos-calculator VERSION 0.1 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

# The interface is QML on WaveOS.Design, which is loaded from Qt's QML import path, where the
# design stage installed it; nothing links to it. Widgets: the menus (Qt.labs.platform) fall
# back on them where the desktop does not take them into its menu bar. Settings (QtCore's QML Settings) came
# with Qt 6.5. Network: Convert mode's exchange rates.
find_package(Qt6 6.5 REQUIRED COMPONENTS Core Gui Network Qml Quick Widgets)
qt_standard_project_setup(REQUIRES 6.5)

qt_add_executable(waveos-calculator
    src/main.cpp
)

qt_add_qml_module(waveos-calculator
    URI WaveOSCalculator
    VERSION 1.0
    SOURCES
        src/Clipboard.h
        src/ExchangeRates.cpp
        src/ExchangeRates.h
    QML_FILES
        qml/Main.qml
        qml/Calculator.qml
        qml/engine.js
        qml/Display.qml
        qml/Keypad.qml
        qml/Key.qml
        qml/Symbol.qml
        qml/SidebarButton.qml
        qml/History.qml
        qml/AppMenuBar.qml
        qml/ConvertDisplay.qml
        qml/units.js
        qml/ProgrammerDisplay.qml
        qml/programmer.js
)

target_link_libraries(waveos-calculator PRIVATE Qt6::Gui Qt6::Network Qt6::Qml Qt6::Quick Qt6::Widgets)
# The generated registration of the QML types includes their headers by bare name.
target_include_directories(waveos-calculator PRIVATE src)

install(TARGETS waveos-calculator RUNTIME DESTINATION bin)
install(FILES org.waveos.Calculator.desktop DESTINATION share/applications)
