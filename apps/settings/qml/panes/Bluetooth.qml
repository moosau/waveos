import QtQuick
import WaveOS.Design
import WaveOSSettings

// Bluetooth: on or off, the devices paired with, and the ones nearby, as WaveOS lists
// them. Nearby devices are sought only while this page shows.
Pane {
    id: pane
    title: "Bluetooth"

    readonly property var paired: bluetooth.devices.filter(device => device.paired)
    readonly property var nearby: bluetooth.devices.filter(device => !device.paired)

    Component.onCompleted: bluetooth.active = true
    Component.onDestruction: bluetooth.active = false

    // As WaveOS opens Bluetooth: its icon, what it is for and its switch in a box at the
    // top, and under them, in the same box, the name this computer is found by. With no
    // Bluetooth the box is still there, its switch off and greyed, as WaveOS keeps it.
    Group {
        PaneHeader {
            title: "Bluetooth"
            description: bluetooth.available
                ? "Connect to accessories you can use for activities such as streaming music, typing, and gaming."
                : "This computer has no Bluetooth, or it is switched off in its firmware."
            iconSource: "qrc:/symbols/bluetooth.svg"

            Switch {
                controlSize: Look.headerSwitchSize
                enabled: bluetooth.available
                checked: bluetooth.available && bluetooth.powered
                onToggled: bluetooth.setPowered(checked)
            }
        }
        Note {
            visible: bluetooth.powered && bluetooth.alias.length > 0
            leftPadding: 0
            rightPadding: 0
            topPadding: Look.bluetoothNamePadding
            bottomPadding: Look.bluetoothNamePadding
            text: "This computer is discoverable as “" + bluetooth.alias + "” while Bluetooth Settings is open."
        }
    }
    Note {
        visible: bluetooth.problem.length > 0
        color: Tokens.colors.accentsRed
        text: bluetooth.problem
    }
    Group {
        visible: bluetooth.available && bluetooth.powered && pane.paired.length > 0
        title: "My Devices"

        Repeater {
            model: pane.paired

            Setting {
                id: device
                required property var modelData
                title: modelData.name
                iconSource: "image://icon/" + modelData.icon
                iconColorName: "graysGray"
                subtitle: modelData.busy ? "Connecting…" : (modelData.connected ? "Connected" : "Not Connected")

                // As WaveOS ends a device's row: an info mark, which opens what can be
                // done with the device.
                TrailingAccessory {
                    anchors.verticalCenter: parent.verticalCenter
                    kind: TrailingAccessory.Info
                    enabled: !device.modelData.busy
                    onClicked: deviceActions.popup()
                }
                Menu {
                    id: deviceActions
                    MenuItem {
                        text: device.modelData.connected ? "Disconnect" : "Connect"
                        onTriggered: device.modelData.connected ? bluetooth.disconnectDevice(device.modelData.path) : bluetooth.connectDevice(device.modelData.path)
                    }
                    MenuItem {
                        text: "Forget This Device…"
                        onTriggered: bluetooth.forget(device.modelData.path)
                    }
                }
            }
        }
    }

    Group {
        visible: bluetooth.available && bluetooth.powered
        title: "Nearby Devices"

        Repeater {
            model: pane.nearby

            Setting {
                id: found
                required property var modelData
                title: modelData.name
                iconSource: "image://icon/" + modelData.icon
                iconColorName: "graysGray"
                subtitle: modelData.busy ? "Pairing… confirm the code on both devices if asked" : ""

                PushButton {
                    enabled: !found.modelData.busy
                    text: "Connect"
                    onClicked: bluetooth.connectDevice(found.modelData.path)
                }
            }
        }
        Setting {
            visible: pane.nearby.length === 0
            title: "Looking for devices…"
        }
    }
    Note {
        visible: bluetooth.available && bluetooth.powered
        text: "To pair a device, put it in pairing mode. It appears here when it is in reach."
    }
}
