import QtQuick
import WaveOS.Design as D
import WaveOSShell

// The menu under the battery in the menu bar, laid out as the design's Battery menu
// (Look.statusMenu…): "Battery" and how full it is, what the machine runs on, the energy
// modes it has (Low Power, and High Power where the machine can), the apps using a lot of
// energy, and the way to the rest in Settings.
DropMenu {
    id: menu

    readonly property var profiles: battery.profiles
    readonly property bool hasModes: profiles.indexOf("power-saver") >= 0 || profiles.indexOf("performance") >= 0

    // An energy mode: a disc with its sign, filled with the accent while the mode is on,
    // and its name. Pressed, the mode is switched on, or back to the usual one; the menu
    // stays open, as on WaveOS. It is not an entry of the menu, which would close it.
    component Mode: Item {
        id: mode

        property string text: ""
        // The power profile it stands for.
        property string profile: ""
        readonly property bool present: battery.profiles.indexOf(profile) >= 0
        readonly property bool on: battery.profile === profile
        default property alias sign: disc.data

        visible: present
        height: present ? implicitHeight : 0
        implicitHeight: Look.statusMenuRowHeight
        implicitWidth: Look.statusMenuWidth - D.Tokens.menuLooks.padding[1] - D.Tokens.menuLooks.padding[3]

        D.SquircleRect {
            x: -D.Tokens.menuLooks.highlightOutset
            width: parent.width + 2 * D.Tokens.menuLooks.highlightOutset
            height: parent.height
            radius: D.Tokens.menuLooks.highlightRadius
            visible: hover.hovered
            color: D.Tokens.colors.fillsVibrantSecondaryAlpha
        }
        Rectangle {
            id: disc
            x: Look.statusMenuInset - D.Tokens.menuLooks.padding[3]
            anchors.verticalCenter: parent.verticalCenter
            width: Look.statusMenuDisc
            height: Look.statusMenuDisc
            radius: width / 2
            color: mode.on ? D.Tokens.colors.accent : D.Tokens.colors.fillsVibrantSecondaryAlpha
        }
        Text {
            x: Look.statusMenuNameEdge - D.Tokens.menuLooks.padding[3]
            y: Look.statusMenuRowBaseline - baselineOffset
            text: mode.text
            color: D.Tokens.dark ? Qt.rgba(1, 1, 1, 0.85) : Qt.rgba(0, 0, 0, 0.85)
            font.pixelSize: D.Tokens.bodyRegular.pixelSize
            font.weight: D.Tokens.menuLooks.labelWeight
        }
        HoverHandler {
            id: hover
        }
        TapHandler {
            onTapped: battery.profile = mode.on ? "balanced" : mode.profile
        }
    }

    panelWidth: Look.statusMenuWidth

    StatusMenuText {
        kind: "title"
        text: "Battery"
        detail: battery.percent + "%"
    }
    StatusMenuText {
        kind: "subtitle"
        text: "Power Source: " + (battery.onBattery ? "Battery" : "Power Adapter")
    }
    DropMenuSeparator {
        leftPadding: Look.statusMenuInset - D.Tokens.menuLooks.padding[3]
        rightPadding: Look.statusMenuInset - D.Tokens.menuLooks.padding[1]
    }

    StatusMenuText {
        kind: "heading"
        present: menu.hasModes
        text: "Energy Mode"
    }
    Mode {
        id: low
        text: "Low Power"
        profile: "power-saver"

        // A battery with little left in it: its case fainter than what is in it.
        Item {
            readonly property color ink: low.on ? D.Tokens.colors.labelsWhite : D.Tokens.colors.labelsVibrantSecondaryAlpha
            anchors.centerIn: parent
            width: Look.statusMenuBatterySize
            height: Look.statusMenuBatterySize

            D.SymbolIcon {
                anchors.fill: parent
                source: "qrc:/symbols/battery-0.svg"
                color: Qt.rgba(parent.ink.r, parent.ink.g, parent.ink.b, parent.ink.a * 0.5)
            }
            Rectangle {
                x: Look.statusMenuBatteryLeft
                anchors.verticalCenter: parent.verticalCenter
                width: Look.statusMenuBatteryFillWidth
                height: Look.statusMenuBatteryFillHeight
                radius: 1
                color: parent.ink
            }
        }
    }
    Mode {
        id: high
        text: "High Power"
        profile: "performance"

        D.SymbolIcon {
            anchors.centerIn: parent
            size: Look.menuSymbolSize
            source: "qrc:/symbols/menu-highpower.svg"
            color: high.on ? D.Tokens.colors.labelsWhite : D.Tokens.colors.labelsVibrantSecondaryAlpha
        }
    }
    DropMenuSeparator {
        present: menu.hasModes
        leftPadding: Look.statusMenuInset - D.Tokens.menuLooks.padding[3]
        rightPadding: Look.statusMenuInset - D.Tokens.menuLooks.padding[1]
    }

    // WaveOS does not yet tell which apps use a lot of energy; it shows this line until it can.
    StatusMenuText {
        text: "No Apps Using Significant Energy"
    }
    DropMenuSeparator {
        leftPadding: Look.statusMenuInset - D.Tokens.menuLooks.padding[3]
        rightPadding: Look.statusMenuInset - D.Tokens.menuLooks.padding[1]
    }

    DropMenuItem {
        implicitHeight: Look.batterySettingsHeight
        bottomPadding: 2 * Look.statusMenuSettingsRise
        leftPadding: Look.statusMenuInset - D.Tokens.menuLooks.padding[3]
        text: "Battery Settings…"
        onTriggered: machine.openSettings("Battery")
    }
}
