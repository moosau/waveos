import QtQuick
import WaveOS.Design
import WaveOSSettings

// Firewall: on or off. When it is on, connections that other computers start to this
// one are refused, and the ones this computer starts are let through.
Pane {
    id: pane
    title: "Firewall"

    Group {
        visible: !firewall.installed
        Setting {
            title: "The firewall is not installed."
        }
    }

    // As WaveOS's pages open: the firewall's icon, what it does, and its switch, in a box
    // at the top.
    Group {
        visible: firewall.installed

        PaneHeader {
            title: "Firewall"
            description: firewall.busy ? "Changing…"
                : firewall.enabled
                ? "Incoming connections are blocked. Apps on this computer can still reach the internet and other computers."
                : "Turn the firewall on to block connections that other computers try to open to this one. Changing it needs an administrator's password."
            iconSource: "qrc:/symbols/pane-firewall.svg"
            iconColorName: "accentsOrange"

            Switch {
                controlSize: Look.headerSwitchSize
                enabled: !firewall.busy
                checked: firewall.enabled
                onToggled: firewall.setEnabled(checked)
            }
        }
    }
    Note {
        visible: firewall.problem.length > 0
        color: Tokens.colors.accentsRed
        text: firewall.problem
    }
}
