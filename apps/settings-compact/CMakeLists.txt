find_package(Qt6 REQUIRED COMPONENTS Quick QuickControls2 DBus)
find_package(KF6WindowSystem REQUIRED)

qt_add_executable(waveos-settings-compact
    src/main.cpp
    src/settingsbackend.h
    src/settingsbackend.cpp
)

qt_add_qml_module(waveos-settings-compact
    URI WaveOS.SettingsCompact
    VERSION 1.0
    RESOURCE_PREFIX /qt/qml
    QML_FILES
        qml/Main.qml
        qml/SettingRow.qml
        qml/Segmented.qml
        qml/ValueSlider.qml
        qml/PaneAppearance.qml
        qml/PaneWallpaper.qml
        qml/PaneDock.qml
        qml/PaneMenuBar.qml
        qml/PaneNotifications.qml
        qml/PaneSound.qml
        qml/PaneNetwork.qml
        qml/PaneDisplay.qml
        qml/PaneGeneral.qml
        qml/PaneUpdates.qml
        qml/PaneShortcuts.qml
        qml/PaneAccessibility.qml
)

target_link_libraries(waveos-settings-compact PRIVATE
    Qt6::Quick
    Qt6::QuickControls2
    Qt6::DBus
    WaveOS::Kit
    WaveOS::Prefs
)
