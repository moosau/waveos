import QtQuick
import QtQuick.Effects
import WaveOS.Design
import WaveOSFiles

// A small window of Files's own beside its windows (Get Info, View Options): the kit's
// window corners, shadow and colour, a short title bar with the traffic lights at its
// left, a hairline under it, and the content under that. Dragging the title bar moves
// it; Escape and Ctrl+W close it. `utility` gives it the kit's Utility Panel (the smaller
// lights, only close usable, a 24-point bar with the title in its middle, as View Options
// is); without, a window's lights on a 31-point bar with the title at its left
// after the item's small icon (`titleIcon`), as WaveOS's Get Info has it (Look).
Window {
    id: panel

    property bool utility: false
    property string titleIcon: ""
    default property alias content: body.data
    readonly property var look: Tokens.windowLooks.utilityPanel
    readonly property real barHeight: utility ? look.titleBarHeight : Look.infoBarHeight
    readonly property real radius: utility ? look.radius : Tokens.windowRadius
    readonly property bool windowActive: Tokens.alwaysActive || active
    // The content's own height, for a window as tall as what it shows.
    readonly property real bodyHeight: body.childrenRect.height

    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"
    visible: false

    readonly property color shadowColor: Tokens.windowShadow[0].color
    readonly property color hairlineColor: (Tokens.dark ? Tokens.shadowsDarkSecondary : Tokens.windowShadow)[1].color
    WindowShadow {
        window: panel
        shown: true
        radius: panel.radius
        blur: Tokens.windowShadow[0].blur
        offset: Tokens.windowShadow[0].y
        strength: panel.shadowColor.a
        edge: panel.hairlineColor.a
    }

    // Only while it is the window in use: Qt counts a window's shortcuts as its Files
    // window's too, and two panels' alike would cancel each other out.
    Shortcut {
        sequences: ["Escape", "Ctrl+W"]
        enabled: panel.active
        onActivated: panel.close()
    }

    Item {
        id: frame
        anchors.fill: parent

        SquircleRect {
            id: shape
            anchors.fill: parent
            radius: panel.radius
            color: "white"
            visible: false
            layer.enabled: true
        }

        Item {
            anchors.fill: parent
            layer.enabled: true
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: shape
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1
            }

            Rectangle {
                anchors.fill: parent
                color: Tokens.colors.windowBackground
            }

            Item {
                id: body
                y: panel.barHeight
                width: parent.width
                height: parent.height - y
            }

            Item {
                width: parent.width
                height: panel.barHeight

                WindowMover {
                    anchors.fill: parent
                }
                WindowControls {
                    x: panel.utility ? panel.look.controlsInset : Look.infoControlsX
                    y: panel.utility ? (parent.height - height) / 2 : Look.infoControlsCentre - height / 2
                    style: panel.utility ? WindowControls.Utility : WindowControls.Standard
                    minimizable: !panel.utility
                    zoomable: false
                }
                Image {
                    visible: !panel.utility && panel.titleIcon !== ""
                    x: Look.infoTitleX - width - 4
                    anchors.verticalCenter: title.verticalCenter
                    width: 14
                    height: 14
                    sourceSize: Qt.size(28, 28)
                    source: panel.titleIcon
                    fillMode: Image.PreserveAspectFit
                }
                Text {
                    id: title
                    x: panel.utility ? (parent.width - width) / 2 : Look.infoTitleX
                    y: (panel.utility ? parent.height / 2 : Look.infoControlsCentre) - height / 2
                    width: Math.min(implicitWidth, parent.width - (panel.utility ? 2 * 60 : Look.infoTitleX + 12))
                    elide: Text.ElideMiddle
                    textFormat: Text.PlainText
                    text: panel.title
                    font.pixelSize: panel.look.titleFont.size
                    font.weight: panel.look.titleFont.weight
                    color: panel.windowActive ? Tokens.colors.labelsPrimary : Tokens.colors.labelsTertiary
                }
                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 1
                    color: panel.utility ? Tokens.colors.labelsQuaternary : Look.ink(Look.infoRuleInk)
                }
            }
        }

        // The line just inside a dark window.
        SquircleRect {
            anchors.fill: parent
            visible: Tokens.dark
            radius: panel.radius
            color: "transparent"
            border.width: 1
            border.color: Tokens.colors.windowRim
        }
    }
}
