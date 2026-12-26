find_package(Qt6 REQUIRED COMPONENTS Quick QuickControls2 DBus Gui)
find_package(LayerShellQt REQUIRED)
find_package(KF6WindowSystem REQUIRED)
find_package(KWayland REQUIRED)

# Must be set before qt_add_qml_module() so ShellState is exported as a QML
# singleton in the generated qmldir.
set_source_files_properties(qml/ShellState.qml PROPERTIES
    QT_QML_SINGLETON_TYPE TRUE
)

qt_add_executable(waveos-fallback-shell
    src/main.cpp
    src/shellbackend.h
    src/shellbackend.cpp
    src/windowmanager.h
    src/windowmanager.cpp
    src/notificationdaemon.h
    src/notificationdaemon.cpp
    src/iconprovider.h
    src/iconprovider.cpp
)

qt_add_qml_module(waveos-fallback-shell
    URI WaveOS.FallbackShell
    VERSION 1.0
    RESOURCE_PREFIX /qt/qml
    QML_FILES
        qml/ShellState.qml
        qml/Desktop.qml
        qml/Dim.qml
        qml/TopBar.qml
        qml/BarIconButton.qml
        qml/BarMenuLabel.qml
        qml/Dock.qml
        qml/DockAppIcon.qml
        qml/Overlay.qml
        qml/MenuList.qml
        qml/MenuPanel.qml
        qml/CCSlider.qml
        qml/CCToggleTile.qml
        qml/ControlCenterPanel.qml
        qml/NotificationCenterPanel.qml
        qml/SpotlightPanel.qml
        qml/MissionControlPanel.qml
        qml/AppLauncherPanel.qml
        qml/AboutPanel.qml
        qml/ConfirmPanel.qml
        qml/Toasts.qml
    RESOURCES
        assets/wallpaper-golden-gate.jpg
        assets/icons/waveos-files.png
        assets/icons/waveos-browser.png
        assets/icons/waveos-messages.png
        assets/icons/waveos-mail.png
        assets/icons/waveos-photos.png
        assets/icons/waveos-calendar.png
        assets/icons/waveos-notes.png
        assets/icons/waveos-music.png
        assets/icons/waveos-store.png
        assets/icons/waveos-camera.png
        assets/icons/waveos-calculator.png
        assets/icons/waveos-editor.png
        assets/icons/waveos-terminal.png
        assets/icons/waveos-settings.png
        assets/icons/waveos-gallery.png
        assets/icons/waveos-launchpad.png
        assets/icons/waveos-downloads.png
        assets/icons/waveos-trash.png
)

target_link_libraries(waveos-fallback-shell PRIVATE
    Qt6::Quick
    Qt6::QuickControls2
    Qt6::DBus
    Qt6::Gui
    LayerShellQt::Interface
    Plasma::KWaylandClient
    KF6::WindowSystem
    WaveOS::Kit
    WaveOS::Prefs
)
