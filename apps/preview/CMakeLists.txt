cmake_minimum_required(VERSION 3.21)
project(waveos-preview VERSION 0.1 LANGUAGES CXX)

include(../../framework/application.cmake)
set(CMAKE_AUTORCC ON)

# The interface is QML on WaveOS.Design, which is loaded from Qt's QML import path, where the
# design stage installed it; nothing links to it. PDFs are drawn by Qt PDF (QtQuick.Pdf,
# from qml6-module-qtquick-pdf, which Qt's PDFium is inside); pictures by Qt's own image
# readers. The open dialog is the desktop's (widgets).
find_package(Qt6 6.7 REQUIRED COMPONENTS Core Gui DBus Qml Quick QuickControls2 Widgets Pdf PrintSupport)
# Markup is written into a PDF with libqpdf (libqpdf30, which the system's printing filters
# bring), loaded when it is first needed (src/Annotations.cpp): nothing links to it, and its
# development package is not needed.
# Show in Files and Open With go through KIO.
find_package(KF6KIO REQUIRED)
# The window manager draws the window's shadow and brings a window forward when asked.
find_package(KF6WindowSystem REQUIRED)
qt_standard_project_setup(REQUIRES 6.7)

qt_add_executable(waveos-preview
    src/main.cpp
    src/Preview.cpp
    src/Preview.h
)
target_include_directories(waveos-preview PRIVATE src)

# Preview's own layout figures are a singleton; every colour, font and control comes from
# WaveOS.Design.
set_source_files_properties(qml/Look.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
qt_add_qml_module(waveos-preview
    URI WaveOSPreview
    VERSION 1.0
    DEPENDENCIES
        WaveOS.Design
    SOURCES
        ${WAVEOS_WINDOW_SOURCES}
        src/Annotations.cpp
        src/Annotations.h
        src/PictureEditor.cpp
        src/PictureEditor.h
    QML_FILES
        qml/PreviewWindow.qml
        qml/PreviewPreferences.qml
        qml/PreviewNavigation.qml
        qml/MarkupController.qml
        qml/EditHistory.qml
        qml/PreviewWorkspace.qml
        qml/Look.qml
        qml/PreviewToolbar.qml
        qml/PreviewMenu.qml
        qml/Sidebar.qml
        qml/FindBar.qml
        qml/PdfMatches.qml
        qml/PdfView.qml
        qml/ImageView.qml
        qml/ContactSheet.qml
        qml/InfoPanel.qml
        qml/AppMenuBar.qml
        qml/MarkupBar.qml
        qml/MarkupLayer.qml
        qml/SignatureSheet.qml
        qml/AdjustColor.qml
        qml/AdjustSize.qml
        qml/markup.js
)

# The symbols Preview shows in its toolbar (shared/symbols).
file(GLOB waveos_symbols RELATIVE ${CMAKE_CURRENT_SOURCE_DIR} ../../framework/symbols/*.svg)
foreach(symbol ${waveos_symbols})
    get_filename_component(symbol_name ${symbol} NAME)
    set_source_files_properties(${symbol} PROPERTIES QT_RESOURCE_ALIAS ${symbol_name})
endforeach()
qt_add_resources(waveos-preview "symbols" PREFIX "/symbols" FILES ${waveos_symbols})

target_link_libraries(waveos-preview PRIVATE
    Qt6::Gui Qt6::DBus Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::Widgets Qt6::Pdf Qt6::PrintSupport
    KF6::KIOCore KF6::KIOGui KF6::KIOWidgets KF6::WindowSystem)

install(TARGETS waveos-preview RUNTIME DESTINATION bin)
install(FILES org.waveos.Preview.desktop DESTINATION share/applications)

waveos_window(waveos-preview)
