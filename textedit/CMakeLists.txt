cmake_minimum_required(VERSION 3.21)
project(waveos-textedit VERSION 0.1 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)
set(CMAKE_AUTORCC ON)

# The interface is QML on WaveOS.Design, which is loaded from Qt's QML import path, where the
# design stage installed it; nothing links to it. The text is Qt's QTextDocument; the
# open and save dialogs, the colour picker and the print and page setup dialogs are the
# desktop's (widgets; pages are printed and written to PDF with Qt's printing). Spelling is checked
# with Enchant, which is loaded when it is first needed (src/Spelling.cpp), not linked to.
find_package(Qt6 6.7 REQUIRED COMPONENTS Core Gui DBus Qml Quick QuickControls2 Widgets PrintSupport)
# The window manager draws the window's shadow and brings a window forward when asked.
find_package(KF6WindowSystem REQUIRED)
qt_standard_project_setup(REQUIRES 6.7)

qt_add_executable(waveos-textedit
    src/main.cpp
    src/TextEdit.cpp
    src/TextEdit.h
    src/IconProvider.h
    icons/icons.qrc
)
target_include_directories(waveos-textedit PRIVATE src)

# TextEdit's own layout figures are a singleton; every colour, font and control comes from
# WaveOS.Design.
set_source_files_properties(qml/Look.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
qt_add_qml_module(waveos-textedit
    URI WaveOSTextEdit
    VERSION 1.0
    DEPENDENCIES
        WaveOS.Design
    SOURCES
        src/DocumentHandler.cpp
        src/DocumentHandler.h
        src/Rtf.cpp
        src/Rtf.h
        src/WindowShadow.cpp
        src/WindowShadow.h
        src/Spelling.cpp
        src/Spelling.h
    QML_FILES
        qml/DocumentWindow.qml
        qml/Look.qml
        qml/DocumentTitle.qml
        qml/FormatBar.qml
        qml/FormatColorWell.qml
        qml/Ruler.qml
        qml/FindBar.qml
        qml/AppMenuBar.qml
        qml/TextMenu.qml
        qml/TextMenuItem.qml
        qml/TextContextMenu.qml
        qml/PanelWindow.qml
        qml/SpellingPanel.qml
        qml/FontsPanel.qml
        qml/ColorsPanel.qml
)

target_link_libraries(waveos-textedit PRIVATE
    Qt6::Gui Qt6::DBus Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::Widgets Qt6::PrintSupport
    KF6::WindowSystem)

install(TARGETS waveos-textedit RUNTIME DESTINATION bin)
install(FILES org.waveos.TextEdit.desktop DESTINATION share/applications)
