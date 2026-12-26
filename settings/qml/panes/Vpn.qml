import QtQuick
import QtQuick.Dialogs
import WaveOS.Design
import WaveOSSettings

// VPN, as WaveOS has it: each VPN configuration with its status and a switch to connect
// it, and Add VPN Configuration... under them. They are NetworkManager's VPN and WireGuard
// connections; a configuration is added from the file a VPN service gives (OpenVPN's
// .ovpn, WireGuard's .conf).
Pane {
    id: pane
    title: "VPN"

    Component.onCompleted: machine.readVpns()

    // Connecting takes a moment: the list is read again while this pane shows.
    Timer {
        interval: 3000
        running: pane.visible
        repeat: true
        onTriggered: machine.readVpns()
    }

    Group {
        title: "VPN"

        Setting {
            visible: machine.vpns.length === 0
            title: "No VPN configurations"
        }
        Repeater {
            model: machine.vpns

            Setting {
                id: vpn
                required property var modelData
                title: modelData.name
                status: modelData.active ? "on" : "off"
                statusText: modelData.active ? "Connected" : "Not Connected"
                iconSource: "qrc:/symbols/pane-lock.svg"
                iconColorName: "accentsBlue"
                Switch {
                    controlSize: Look.switchSize
                    checked: vpn.modelData.active
                    onToggled: machine.setVpnActive(vpn.modelData.uuid, checked)
                }
            }
        }
    }
    Note {
        visible: machine.trouble !== ""
        text: machine.trouble
    }

    Footer {
        help: "A VPN connects this computer to a private network over the internet. Add the configuration file your VPN service gives you (an OpenVPN .ovpn file or a WireGuard .conf file), then turn it on here."

        PushButton {
            text: "Add VPN Configuration…"
            onClicked: chooser.open()
        }
    }

    FileDialog {
        id: chooser
        title: "Add VPN Configuration"
        nameFilters: ["VPN configurations (*.ovpn *.conf)"]
        onAccepted: machine.importVpn(selectedFile)
    }
}
