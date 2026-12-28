import QtQuick
import QtQuick.Effects

// The corner readout: keyboard layout, battery, network. It only reports, and it is on
// screen whichever account view is showing.
Row {
    id: status
    spacing: Config.statusAreaSpacing * Config.generalScale
    // Everything in the corner is centred on one line, this row's middle.
    height: Config.statusAreaHeight * Config.generalScale

    // The greeter provides `power` and `network`. A stock SDDM greeter has neither, and
    // then those two readouts are simply absent.
    readonly property var battery: typeof power !== "undefined" ? power : null
    readonly property var link: typeof network !== "undefined" ? network : null

    readonly property string layoutName: {
        if (!keyboard || !keyboard.layouts || keyboard.layouts.length === 0)
            return "";
        return keyboard.layouts[keyboard.currentLayout].shortName.toUpperCase();
    }

    // A button beside this readout shows the layout and lets it be changed.
    property bool layoutChosenBeside: false

    readonly property string networkIcon: {
        if (!link || !link.connected)
            return "wifi-off";
        if (!link.wireless)
            return "ethernet-port";
        if (link.strength >= 75)
            return "wifi";
        if (link.strength >= 50)
            return "wifi-high";
        if (link.strength >= 25)
            return "wifi-low";
        return "wifi-zero";
    }

    WallpaperText {
        anchors.verticalCenter: parent.verticalCenter
        // Where the layout can be changed, the button that changes it names it instead.
        visible: Config.statusAreaDisplayLayout && !status.layoutChosenBeside && status.layoutName.length > 0
        text: status.layoutName
        color: Config.statusAreaColor
        font.family: Config.statusAreaFontFamily
        font.pixelSize: Config.statusAreaFontSize * Config.generalScale
        font.weight: Config.statusAreaFontWeight
    }

    Row {
        anchors.verticalCenter: parent.verticalCenter
        visible: status.battery !== null && status.battery.present
        spacing: Config.statusAreaLabelSpacing * Config.generalScale

        WallpaperText {
            anchors.verticalCenter: parent.verticalCenter
            visible: Config.statusAreaDisplayBatteryPercentage
            text: status.battery ? status.battery.percentage + "%" : ""
            color: Config.statusAreaColor
            font.family: Config.statusAreaFontFamily
            font.pixelSize: Config.statusAreaFontSize * Config.generalScale
            font.weight: Config.statusAreaFontWeight
        }

        // The battery, drawn here so that it is as full as the battery is: an outlined
        // body, the charge inside it, and the terminal at its end.
        Item {
            id: batterySign
            readonly property real unit: Config.generalScale
            readonly property real charge: status.battery ? Math.max(0, Math.min(100, status.battery.percentage)) / 100 : 0
            readonly property bool charging: status.battery !== null && status.battery.charging === true
            // The status colour, mostly see-through: the outline and the terminal.
            readonly property color faint: Qt.rgba(Config.statusAreaColor.r, Config.statusAreaColor.g, Config.statusAreaColor.b, 0.45)
            anchors.verticalCenter: parent.verticalCenter
            width: 25 * unit
            height: 11.5 * unit
            layer.enabled: root.plainDrawing !== true
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: Config.textShadowColor
                shadowBlur: Config.textShadowBlur
                shadowVerticalOffset: Config.textShadowOffset * Config.generalScale
            }

            Rectangle {
                id: batteryBody
                width: 22.5 * batterySign.unit
                height: parent.height
                radius: 3.5 * batterySign.unit
                antialiasing: true
                color: "transparent"
                border.width: batterySign.unit
                border.color: batterySign.faint

                Rectangle {
                    x: 2 * batterySign.unit
                    y: 2 * batterySign.unit
                    width: Math.max(2 * batterySign.unit, (parent.width - 4 * batterySign.unit) * batterySign.charge)
                    height: parent.height - 4 * batterySign.unit
                    radius: 1.8 * batterySign.unit
                    antialiasing: true
                    color: Config.statusAreaColor
                    // Fainter while charging, so the sign over it can be read.
                    opacity: batterySign.charging ? 0.45 : 1
                }
            }
            Rectangle {
                anchors {
                    left: batteryBody.right
                    leftMargin: batterySign.unit
                    verticalCenter: parent.verticalCenter
                }
                width: 1.5 * batterySign.unit
                height: 4 * batterySign.unit
                radius: width / 2
                antialiasing: true
                color: batterySign.faint
            }
            StatusIcon {
                anchors.centerIn: batteryBody
                visible: batterySign.charging
                name: "bolt"
                size: 10 * batterySign.unit
                shadow: false
            }
        }
    }

    StatusIcon {
        anchors.verticalCenter: parent.verticalCenter
        // A cable has no sign: the corner shows wireless strength, or that there is no
        // connection at all.
        visible: status.link !== null && !(status.link.connected && !status.link.wireless)
        name: status.networkIcon
    }
}
