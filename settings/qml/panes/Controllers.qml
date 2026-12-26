import QtQuick
import WaveOS.Design
import WaveOSSettings

// Game Controllers: the gamepads and joysticks connected. Games read them directly.
Pane {
    id: pane
    title: "Game Controllers"

    Component.onCompleted: controllers.active = true
    Component.onDestruction: controllers.active = false

    Group {
        Repeater {
            model: controllers.connected

            Setting {
                required property var modelData
                title: modelData.name
                iconSource: "image://icon/input-gamepad-symbolic"
                iconColorName: "graysGray"
                value: "Connected"
            }
        }
        Setting {
            visible: controllers.connected.length === 0
            title: "No game controller is connected."
        }
    }
    Note {
        text: "Connect a controller with a cable, or pair it in Bluetooth. It appears here as soon as it is connected."
    }
}
