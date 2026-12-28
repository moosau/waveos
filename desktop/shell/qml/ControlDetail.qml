import QtQuick
import WaveOS.Design as D
import WaveOSShell

// A module of Control Center opened out, as the design opens one when its name is clicked:
// the tiles give way to one panel of their glass, the width of Control Center, with the
// module's name and switch at the top, what it has to choose from under that, and the way
// to its pane of Settings at the foot. The chevron before the name, or a press outside the
// panel, goes back to the tiles; Escape closes Control Center.
//
//   network    Wi-Fi's switch and networks (Network, Known and Other), or without Wi-Fi
//              networking's switch and the cable's state
//   bluetooth  Bluetooth's switch and the paired devices, to connect or disconnect
//   display    the screen's brightness, Dark Mode and Night Shift
//   sound      the volume and the outputs, to send sound to
//   focus      Do Not Disturb
//
// Laid out as the Wi-Fi menu is (Look.statusMenu…), in the tiles' white inks.
ControlTile {
    id: panel

    // Control Center's window, for going back and for asking a password.
    property var center
    // Which module; "" and the panel is away.
    property string kind: ""

    readonly property int rowHeight: Look.statusMenuRowHeight
    readonly property bool wifiListing: network.wifiPresent && network.networkingOn && network.wifiOn

    pressable: false
    radius: ControlMetrics.controlPanelRadius
    height: content.height + 2 * ControlMetrics.controlPanelPadding

    // A row of the panel: a disc with a sign (lit when it is the one in use), a name and, at
    // the end, a word or a sign. Pressed, it does what `chosen` says.
    component Choice: Item {
        id: row
        property string glyph: ""
        // A theme icon in place of a sign, for a device of a kind with no sign of its own.
        property string label: ""
        property string trailing: ""
        property string trailingGlyph: ""
        property bool lit: false
        property color litColor: ControlMetrics.controlColors.controlsTint
        property bool busy: false
        signal chosen

        width: parent ? parent.width : 0
        height: panel.rowHeight

        D.SquircleRect {
            anchors.fill: parent
            anchors.leftMargin: ControlMetrics.controlPanelPadding
            anchors.rightMargin: ControlMetrics.controlPanelPadding
            radius: ControlMetrics.controlPanelHoverRadius
            color: ControlMetrics.controlPanelHover
            visible: rowPress.containsMouse
        }
        Rectangle {
            id: rowDisc
            x: Look.statusMenuInset
            anchors.verticalCenter: parent.verticalCenter
            width: Look.statusMenuDisc
            height: Look.statusMenuDisc
            radius: width / 2
            color: row.lit ? row.litColor : ControlMetrics.controlDiscOff
            opacity: row.busy ? 0.5 : 1

            ControlGlyph {
                anchors.centerIn: parent
                kind: row.glyph
                size: Look.statusMenuDisc * 0.58
                ink: ControlMetrics.controlColors.labelsWhite
            }
        }
        Text {
            x: Look.statusMenuNameEdge
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - x - Look.statusMenuInset - trailingText.width - 8
            elide: Text.ElideRight
            text: row.label
            textFormat: Text.PlainText
            color: ControlMetrics.controlPanelInk
            font: ControlMetrics.controlPanelRowFont
        }
        Text {
            id: trailingText
            anchors.right: parent.right
            anchors.rightMargin: Look.statusMenuInset
            anchors.verticalCenter: parent.verticalCenter
            visible: row.trailing.length > 0
            text: row.trailing
            textFormat: Text.PlainText
            color: ControlMetrics.controlPanelSecondary
            font: ControlMetrics.controlDetail
        }
        ControlGlyph {
            anchors.right: parent.right
            anchors.rightMargin: Look.statusMenuLockEnd
            anchors.verticalCenter: parent.verticalCenter
            visible: row.trailingGlyph.length > 0 && row.trailing.length === 0
            kind: row.trailingGlyph
            size: Look.statusMenuLockSize
            ink: ControlMetrics.controlPanelSecondary
        }
        MouseArea {
            id: rowPress
            anchors.fill: parent
            hoverEnabled: true
            onClicked: row.chosen()
        }
    }
    // A plain row: words only, pressed to do something ("Wi-Fi Settings…"), or not
    // (`note`, a line of information).
    component Line: Item {
        id: line
        property string text: ""
        property bool note: false
        signal chosen
        width: parent ? parent.width : 0
        height: panel.rowHeight - 4

        D.SquircleRect {
            anchors.fill: parent
            anchors.leftMargin: ControlMetrics.controlPanelPadding
            anchors.rightMargin: ControlMetrics.controlPanelPadding
            radius: ControlMetrics.controlPanelHoverRadius
            color: ControlMetrics.controlPanelHover
            visible: !line.note && linePress.containsMouse
        }
        Text {
            x: Look.statusMenuInset
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 2 * x
            elide: Text.ElideRight
            text: line.text
            textFormat: Text.PlainText
            color: line.note ? ControlMetrics.controlPanelSecondary : ControlMetrics.controlPanelInk
            font: line.note ? ControlMetrics.controlDetail : ControlMetrics.controlPanelRowFont
        }
        MouseArea {
            id: linePress
            anchors.fill: parent
            enabled: !line.note
            hoverEnabled: true
            onClicked: line.chosen()
        }
    }
    // The name over a group of rows ("Known Networks").
    component Heading: Item {
        property alias text: words.text
        width: parent ? parent.width : 0
        height: Look.statusMenuHeadingHeight
        Text {
            id: words
            x: Look.statusMenuInset
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 4
            textFormat: Text.PlainText
            color: ControlMetrics.controlPanelSecondary
            font: ControlMetrics.controlPanelHeading
        }
    }
    // A line across between groups.
    component Rule: Item {
        width: parent ? parent.width : 0
        height: 9
        Rectangle {
            x: Look.statusMenuInset
            width: parent.width - 2 * x
            anchors.verticalCenter: parent.verticalCenter
            height: 1
            color: ControlMetrics.controlPanelRule
        }
    }
    // A slider on its own row, as Control Center's own (a track with no knob), with a sign
    // before it.
    component Slider: Item {
        id: slider
        property real value: 0
        property string glyph: ""
        signal moved(real value)
        width: parent ? parent.width : 0
        height: ControlMetrics.controlPanelSliderHeight

        ControlGlyph {
            x: Look.statusMenuInset + (Look.statusMenuDisc - width) / 2
            anchors.verticalCenter: parent.verticalCenter
            kind: slider.glyph
            size: ControlMetrics.controlDisplayLowSign
            ink: ControlMetrics.controlColors.labelsVibrantPrimaryAlpha
        }
        Item {
            id: sliderTrack
            x: Look.statusMenuNameEdge
            width: parent.width - x - Look.statusMenuInset - 4
            anchors.verticalCenter: parent.verticalCenter
            height: sliderDrag.pressed ? ControlMetrics.controlTrackHeld : ControlMetrics.controlTrack
            Rectangle {
                anchors.fill: parent
                radius: height / 2
                color: ControlMetrics.controlTrackBack
            }
            Rectangle {
                width: Math.max(parent.height, parent.width * slider.value)
                height: parent.height
                radius: height / 2
                color: ControlMetrics.controlTrackFill
            }
        }
        MouseArea {
            id: sliderDrag
            x: sliderTrack.x
            width: sliderTrack.width
            height: parent.height
            preventStealing: true
            function at(x) {
                return Math.max(0, Math.min(1, x / width));
            }
            onPressed: mouse => slider.moved(at(mouse.x))
            onPositionChanged: mouse => {
                if (pressed) {
                    slider.moved(at(mouse.x));
                }
            }
        }
    }

    function deviceGlyph(icon) {
        if (icon.indexOf("headphone") >= 0 || icon.indexOf("headset") >= 0 || icon.indexOf("audio") >= 0) {
            return "headphones";
        }
        if (icon.indexOf("keyboard") >= 0) {
            return "keyboard";
        }
        if (icon.indexOf("mouse") >= 0 || icon.indexOf("tablet") >= 0) {
            return "mouse";
        }
        return "bluetooth";
    }
    function outputGlyph(kind) {
        return kind === "headphones" ? "headphones" : kind === "bluetooth" ? "headphones"
            : kind === "display" ? "monitor" : "volume-high";
    }
    // A network chosen in the list: joined, left if it is the one joined, or its
    // password asked for first.
    function chooseNetwork(wifi) {
        if (network.joining === wifi.name) {
            return;
        }
        if (wifi.joined) {
            network.leave();
        } else if (wifi.secure && !wifi.known) {
            panel.center.passwordWanted(wifi.name);
        } else {
            network.join(wifi.name);
        }
    }

    Column {
        id: content
        y: ControlMetrics.controlPanelPadding
        width: parent.width

        // The name, with the way back before it and the switch after it.
        Item {
            width: parent.width
            height: ControlMetrics.controlPanelHeader

            Item {
                id: back
                width: ControlMetrics.controlPanelTitleX + title.implicitWidth
                height: parent.height
                ControlGlyph {
                    x: ControlMetrics.controlPanelBackX - width / 2
                    anchors.verticalCenter: parent.verticalCenter
                    kind: "chevron-left"
                    size: ControlMetrics.controlPanelBack
                    ink: backPress.pressed ? ControlMetrics.controlPanelInk : ControlMetrics.controlPanelSecondary
                }
                Text {
                    id: title
                    x: ControlMetrics.controlPanelTitleX
                    anchors.verticalCenter: parent.verticalCenter
                    textFormat: Text.PlainText
                    color: ControlMetrics.controlPanelInk
                    font: ControlMetrics.controlPanelTitle
                    text: panel.kind === "network" ? (network.wifiPresent ? "Wi-Fi" : "Network")
                        : panel.kind === "bluetooth" ? "Bluetooth"
                        : panel.kind === "display" ? "Display"
                        : panel.kind === "sound" ? "Sound"
                        : panel.kind === "focus" ? "Focus" : ""
                }
                D.ActionArea {
                    label: qsTr("Back")
                    id: backPress
                    onClicked: panel.center.closeDetail()
                }
            }
            D.Switch {
                id: moduleSwitch
                anchors.right: parent.right
                anchors.rightMargin: Look.statusMenuInset
                anchors.verticalCenter: parent.verticalCenter
                visible: panel.kind === "network" || (panel.kind === "bluetooth" && bluetooth.available)
                dark: true
                windowActive: true
                controlSize: D.Design.Medium
                enabled: panel.kind !== "bluetooth" || bluetooth.available
                checked: panel.kind === "network" ? (network.wifiPresent ? network.wifiOn && network.networkingOn : network.networkingOn)
                    : panel.kind === "bluetooth" ? bluetooth.available && bluetooth.powered : false
                onToggled: {
                    if (panel.kind === "network") {
                        if (!network.wifiPresent) {
                            network.networkingOn = !network.networkingOn;
                        } else if (!network.networkingOn) {
                            network.networkingOn = true;
                            network.wifiOn = true;
                        } else {
                            network.wifiOn = !network.wifiOn;
                        }
                    } else if (panel.kind === "bluetooth") {
                        bluetooth.setPowered(!bluetooth.powered);
                    }
                    // The machine says what it is: the switch goes back to following it.
                    moduleSwitch.checked = Qt.binding(() => panel.kind === "network"
                        ? (network.wifiPresent ? network.wifiOn && network.networkingOn : network.networkingOn)
                        : bluetooth.available && bluetooth.powered);
                }
            }
        }

        // Wi-Fi.
        Column {
            width: parent.width
            visible: panel.kind === "network"

            Line {
                visible: !network.wifiPresent || network.wired
                note: true
                text: network.wired ? "Ethernet: Connected" : network.networkingOn ? "Ethernet: Not Connected" : "Networking Off"
            }
            Line {
                visible: network.wifiPresent && network.networkingOn && !network.wifiOn
                note: true
                text: "Wi-Fi is off."
            }
            Heading {
                readonly property var known: panel.wifiListing ? network.networks.filter(wifi => wifi.known || wifi.joined) : []
                id: knownHeading
                visible: known.length > 0
                text: known.length === 1 ? "Known Network" : "Known Networks"
            }
            Repeater {
                model: knownHeading.known
                Choice {
                    required property var modelData
                    glyph: "wifi"
                    label: modelData.name
                    lit: modelData.joined || network.joining === modelData.name
                    busy: network.joining === modelData.name
                    trailingGlyph: modelData.secure ? "lock" : ""
                    onChosen: panel.chooseNetwork(modelData)
                }
            }
            Heading {
                readonly property var others: panel.wifiListing ? network.networks.filter(wifi => !wifi.known && !wifi.joined && !wifi.away) : []
                id: otherHeading
                visible: panel.wifiListing
                text: "Other Networks"
            }
            Flickable {
                width: parent.width
                height: Math.min(contentHeight, ControlMetrics.controlPanelMostRows * panel.rowHeight)
                visible: panel.wifiListing
                contentHeight: others.height
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                Column {
                    id: others
                    width: parent.width
                    Repeater {
                        model: otherHeading.others
                        Choice {
                            required property var modelData
                            glyph: "wifi"
                            label: modelData.name
                            lit: network.joining === modelData.name
                            busy: network.joining === modelData.name
                            trailingGlyph: modelData.secure ? "lock" : ""
                            onChosen: panel.chooseNetwork(modelData)
                        }
                    }
                    Line {
                        visible: otherHeading.others.length === 0
                        note: true
                        text: "Looking for networks…"
                    }
                }
            }
            Line {
                visible: panel.wifiListing
                text: "Other Network…"
                onChosen: panel.center.otherWanted()
            }
            Rule {}
            Line {
                text: network.wifiPresent ? "Wi-Fi Settings…" : "Network Settings…"
                onChosen: panel.center.openSettings(network.wifiPresent ? "Wi-Fi" : "Network")
            }
        }

        // Bluetooth.
        Column {
            width: parent.width
            visible: panel.kind === "bluetooth"

            Line {
                visible: !bluetooth.available
                note: true
                text: "Bluetooth is not available on this computer."
            }
            Line {
                visible: bluetooth.available && !bluetooth.powered
                note: true
                text: "Bluetooth is off."
            }
            Heading {
                visible: bluetooth.available && bluetooth.powered
                text: "Devices"
            }
            Repeater {
                model: bluetooth.available && bluetooth.powered ? bluetooth.devices : []
                Choice {
                    required property var modelData
                    glyph: panel.deviceGlyph(modelData.icon)
                    label: modelData.name
                    lit: modelData.connected
                    busy: modelData.busy
                    trailing: modelData.busy ? (modelData.connected ? "Disconnecting…" : "Connecting…") : modelData.connected ? "Connected" : ""
                    onChosen: modelData.connected ? bluetooth.disconnectDevice(modelData.path) : bluetooth.connectDevice(modelData.path)
                }
            }
            Line {
                visible: bluetooth.available && bluetooth.powered && bluetooth.devices.length === 0
                note: true
                text: "No paired devices"
            }
            Rule {}
            Line {
                text: "Bluetooth Settings…"
                onChosen: panel.center.openSettings("Bluetooth")
            }
        }

        // Display.
        Column {
            width: parent.width
            visible: panel.kind === "display"

            Slider {
                visible: brightness.available
                glyph: "display"
                value: brightness.level
                onMoved: value => brightness.setLevel(value)
            }
            Choice {
                glyph: "appearance"
                label: "Dark Mode"
                lit: appearance.dark
                litColor: ControlMetrics.controlColors.labelsWhite
                trailing: appearance.dark ? "On" : "Off"
                onChosen: appearance.dark = !appearance.dark
            }
            Choice {
                visible: systemControls.nightShiftAvailable
                glyph: "nightshift"
                label: "Night Shift"
                lit: systemControls.nightShift
                litColor: ControlMetrics.controlColors.accentsOrange
                trailing: systemControls.nightShift ? "On" : "Off"
                onChosen: systemControls.setNightShift(!systemControls.nightShift)
            }
            Rule {}
            Line {
                text: "Displays Settings…"
                onChosen: panel.center.openSettings("Displays")
            }
        }

        // Sound.
        Column {
            width: parent.width
            visible: panel.kind === "sound"

            Slider {
                glyph: machine.muted || machine.volume <= 0 ? "volume-muted" : "volume-low"
                value: machine.volume
                onMoved: value => machine.setVolume(value)
            }
            Heading {
                text: "Output"
            }
            Repeater {
                model: machine.outputs
                Choice {
                    required property var modelData
                    glyph: panel.outputGlyph(modelData.kind)
                    label: modelData.description
                    lit: modelData.name === machine.output
                    trailingGlyph: modelData.name === machine.output ? "check" : ""
                    onChosen: machine.setOutput(modelData.name)
                }
            }
            Line {
                visible: machine.outputs.length === 0
                note: true
                text: "No output devices"
            }
            Rule {}
            Line {
                text: "Sound Settings…"
                onChosen: panel.center.openSettings("Sound")
            }
        }

        // Focus.
        Column {
            width: parent.width
            visible: panel.kind === "focus"

            Choice {
                glyph: "focus"
                label: "Do Not Disturb"
                lit: notifications.doNotDisturb
                litColor: ControlMetrics.controlFocusSignOn
                trailing: notifications.doNotDisturb ? "On" : ""
                onChosen: notifications.doNotDisturb = !notifications.doNotDisturb
            }
            Rule {}
            Line {
                text: "Focus Settings…"
                onChosen: panel.center.openSettings("Notifications")
            }
        }
    }
}
