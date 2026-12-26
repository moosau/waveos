# Must be set before qt_add_qml_module() so the generated qmldir marks
# KitTokens as a singleton (`singleton KitTokens 1.0 ...`).
set_source_files_properties(qml/KitTokens.qml PROPERTIES
    QT_QML_SINGLETON_TYPE TRUE
)

qt_add_qml_module(waveos-kit
    URI WaveOS.Kit
    VERSION 1.0
    RESOURCE_PREFIX /qt/qml
    QML_FILES
        qml/KitTokens.qml
        qml/GlassSurface.qml
        qml/TrafficLights.qml
        qml/Button.qml
        qml/FloatingSidebar.qml
        qml/SidebarItem.qml
        qml/CapsuleToolbar.qml
        qml/SearchField.qml
        qml/Toggle.qml
        qml/Slider.qml
        qml/GroupedCard.qml
        qml/Icon.qml
)

qt6_add_shaders(waveos-kit "waveos_kit_shaders"
    PREFIX "/qt/qml/WaveOS/Kit"
    FILES
        shaders/liquid_glass.frag
        shaders/glass_shadow.frag
)

target_link_libraries(waveos-kit PRIVATE
    Qt6::Quick
    Qt6::QuickControls2
)

add_library(WaveOS::Kit ALIAS waveos-kit)

# Install the module into Qt's QML import path so every program that imports WaveOS.Kit
# (the fallback shell, the compact settings app and the gallery) finds it there.
if(NOT QT6_INSTALL_QML)
    include(GNUInstallDirs)
    set(QT6_INSTALL_QML "${CMAKE_INSTALL_LIBDIR}/qt6/qml")
endif()
install(TARGETS waveos-kit waveos-kitplugin
    LIBRARY DESTINATION ${QT6_INSTALL_QML}/WaveOS/Kit
)
install(FILES
    ${CMAKE_CURRENT_BINARY_DIR}/qmldir
    ${CMAKE_CURRENT_BINARY_DIR}/waveos-kit.qmltypes
    DESTINATION ${QT6_INSTALL_QML}/WaveOS/Kit
)
