import QtQuick
import WaveOS.Design as D
import WaveOSShell

// One tile of Control Center: a piece of glass of its own, with what is put in it drawn
// on top. Pressed, it shrinks a little and settles back cleanly, with no spring.
Item {
    id: tile

    // The corners. A tile one unit high is a capsule.
    property real radius: height / 2
    // Whether pressing it does anything. A tile that only holds other controls, such as
    // a slider, does not shrink when pressed.
    property bool pressable: true
    // Switched on: the whole tile is filled, as a round toggle is.
    property bool on: false
    // Lying on other glass (a preview in the edit panel): a shade over it in place of glass
    // of its own, which would blur what is blurred already. The panel's loader says so
    // (its `preview`), so that a preview never makes glass only to hide it.
    property bool onGlass: parent ? parent.preview === true : false
    // A press on the tile opens it out (opened) in place of doing what it does (tapped):
    // a toggle whose disc does that, and whose name opens it.
    property bool opensOnPress: false
    default property alias content: holder.data

    signal tapped
    signal opened

    readonly property bool held: area.pressed && tile.pressable

    scale: held ? ControlMetrics.controlPressScale : 1
    Behavior on scale {
        NumberAnimation {
            duration: tile.held ? D.Motion.instant : D.Motion.control
            easing.type: D.Motion.outCubic
        }
    }

    Loader {
        anchors.fill: parent
        active: !tile.onGlass
        sourceComponent: Glass {
            radius: tile.radius
            // Dark glass with white signs whenever the tiles lie on a picture.
            dark: ControlMetrics.controlOnDark
            material: ControlMetrics.lens
            materialSaturation: 1.06
            rimBright: ControlMetrics.rimBright
            rimDim: ControlMetrics.rimDim
            variant: ControlMetrics.controlClear ? Glass.Clear : Glass.Regular
        }
    }
    D.SquircleRect {
        anchors.fill: parent
        visible: !tile.onGlass
        radius: Math.min(tile.radius, height / 2)
        readonly property color solid: D.Tokens.darkColors.sidebarGlassInactive
        color: Qt.rgba(solid.r, solid.g, solid.b, Look.glassOpacity)
        border.width: 1
        border.color: ControlMetrics.edge
    }
    D.SquircleRect {
        anchors.fill: parent
        visible: tile.onGlass
        radius: Math.min(tile.radius, height / 2)
        color: ControlMetrics.controlEditPreview
    }
    D.SquircleRect {
        anchors.fill: parent
        radius: Math.min(tile.radius, height / 2)
        color: ControlMetrics.controlDiscOn
        opacity: tile.on ? 1 : 0
        visible: opacity > 0
        Behavior on opacity {
            NumberAnimation {
                duration: D.Motion.instant
                easing.type: D.Motion.outCubic
            }
        }
    }

    // Under the tile's content, so a control in the tile takes its own presses, and a
    // press anywhere else on the tile stops here and does not close Control Center.
    MouseArea {
        id: area
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onClicked: mouse => {
            if (tile.pressable && mouse.button === Qt.LeftButton) {
                if (tile.opensOnPress) {
                    tile.opened();
                } else {
                    tile.tapped();
                }
            }
        }
    }

    Item {
        id: holder
        anchors.fill: parent
    }
}
