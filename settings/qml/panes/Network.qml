import QtQuick
import WaveOS.Design
import WaveOSSettings

// Network, as WaveOS lays it out: the services connected
// first, each in a box of its own with its large icon tile, its name and a dot and a word
// for how it is doing; then the firewall; then, under Other Services, those not connected.
// Each leads to its page where it has one (Wi-Fi's is the Wi-Fi pane). Under them, the "…"
// pull-down (networking as a whole on or off) and help.
Pane {
    id: pane
    title: "Network"

    readonly property bool wifiConnected: network.networkingOn && network.wifiOn && network.wifiName.length > 0
    readonly property bool wiredConnected: network.networkingOn && network.wired

    component WifiRow: Setting {
        title: "Wi-Fi"
        iconSource: "qrc:/symbols/wifi.svg"
        iconColorName: "accentsBlue"
        iconSize: AccessoryIcon.Large
        status: !network.networkingOn || !network.wifiOn ? "off" : network.wifiName.length > 0 ? "on" : "not"
        statusText: status === "off" ? "Off" : status === "on" ? "Connected" : "Not connected"
        opens: true
        onActivated: pane.openPane("Wi-Fi")
    }
    component EthernetRow: Setting {
        title: "Ethernet"
        iconSource: "qrc:/symbols/pane-ethernet.svg"
        iconColorName: "graysGray"
        iconSize: AccessoryIcon.Large
        status: !network.networkingOn ? "off" : network.wired ? "on" : "not"
        statusText: status === "off" ? "Off" : status === "on" ? "Connected" : "Not connected"
    }

    // Connected: each in its own box.
    Group {
        visible: network.wifiPresent && pane.wifiConnected
        WifiRow {}
    }
    Group {
        visible: pane.wiredConnected
        EthernetRow {}
    }

    Group {
        Setting {
            title: "Firewall"
            iconSource: "qrc:/symbols/pane-firewall.svg"
            iconColorName: "accentsOrange"
            iconSize: AccessoryIcon.Large
            status: firewall.installed && firewall.enabled ? "on" : "off"
            statusText: !firewall.installed ? "Not installed" : firewall.enabled ? "Active" : "Inactive"
            opens: true
            onActivated: pane.openPane("Firewall")
        }
        // The VPN configurations, as WaveOS lists VPN among the services; their page has
        // each one with its switch.
        Setting {
            Component.onCompleted: machine.readVpns()
            readonly property int connected: machine.vpns.filter(vpn => vpn.active).length
            title: "VPN"
            iconSource: "qrc:/symbols/pane-lock.svg"
            iconColorName: "accentsBlue"
            iconSize: AccessoryIcon.Large
            status: connected > 0 ? "on" : "off"
            statusText: machine.vpns.length === 0 ? "Not configured" : connected > 0 ? "Connected" : "Not connected"
            opens: true
            onActivated: pane.openPane("VPN")
        }
    }

    // Not connected, together.
    Group {
        title: "Other Services"
        visible: (network.wifiPresent && !pane.wifiConnected) || !pane.wiredConnected

        WifiRow {
            visible: network.wifiPresent && !pane.wifiConnected
        }
        EthernetRow {
            visible: !pane.wiredConnected
        }
    }

    Footer {
        help: "Each way this computer connects to a network is a service: Wi-Fi, Ethernet, a VPN. Those connected are at the top, with a green dot; the others are under Other Services. The firewall keeps other computers from connecting to this one. Turn Off Networking, in the … menu, takes this computer off every network at once."

        // The "…" pull-down, as WaveOS's: what is done to networking as a whole.
        PullDownButton {
            text: "…"
            menu: Menu {
                MenuItem {
                    text: network.networkingOn ? "Turn Off Networking" : "Turn On Networking"
                    onTriggered: network.networkingOn = !network.networkingOn
                }
            }
        }
    }
}
