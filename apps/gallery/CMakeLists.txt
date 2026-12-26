qt_add_executable(waveos-gallery
    src/main.cpp
)

qt_add_qml_module(waveos-gallery
    URI WaveOS.Gallery
    VERSION 1.0
    RESOURCE_PREFIX /qt/qml
    QML_FILES
        qml/Main.qml
)

target_link_libraries(waveos-gallery PRIVATE
    Qt6::Quick
    Qt6::QuickControls2
    WaveOS::Kit
)
