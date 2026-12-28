import QtQuick
import QtQuick.Shapes
import WaveOS.Design
import WaveOSStore

// The Store's button for an app: Get while it is not installed, Open once it is,
// Update while an update waits; while it is being installed, removed or updated, a ring
// that fills as it goes, with a square in it that stops it (a ring going round while how
// far it has got is not known). Small (66 x 26, grey with the word in the accent) in lists;
// `prominent` (filled with the accent, the word white) at the top of an app's page.
Item {
    id: button

    required property string appKey
    property bool prominent: false
    // Set by the page: a removal, which this button does not offer, shows as working too.
    readonly property string appState: (store.revision, store.stateOf(appKey))
    readonly property real progress: (store.revision, store.progressOf(appKey))
    readonly property bool working: appState === "installing" || appState === "removing" || appState === "updating"
    readonly property string word: appState === "installed" ? "Open" : appState === "update" ? "Update" : "Get"

    readonly property color accent: Tokens.colors.accent
    readonly property real fullHeight: prominent ? Look.bigButtonHeight : Look.buttonHeight

    visible: appState !== "unavailable"
    implicitWidth: working ? fullHeight
                           : Math.max(prominent ? Look.bigButtonWidth : Look.buttonWidth,
                                      label.implicitWidth + 2 * Look.buttonPadding)
    implicitHeight: fullHeight

    function act() {
        if (button.working)
            store.cancel(button.appKey);
        else if (button.appState === "installed")
            store.open(button.appKey);
        else if (button.appState === "update")
            store.update(button.appKey);
        else
            store.install(button.appKey);
    }

    // The capsule.
    Rectangle {
        anchors.right: parent.right
        width: parent.implicitWidth
        height: parent.height
        radius: height / 2
        visible: !button.working
        color: button.prominent ? (press.pressed ? Qt.darker(button.accent, 1.15) : button.accent)
             : press.pressed ? Qt.darker(Tokens.dark ? Look.buttonFillDark : Look.buttonFillLight, 1.06)
             : (Tokens.dark ? Look.buttonFillDark : Look.buttonFillLight)

        Text {
            id: label
            anchors.centerIn: parent
            text: button.word
            color: button.prominent ? "white" : button.accent
            font.pixelSize: button.prominent ? Look.bigButtonFontSize : Look.buttonFontSize
            font.weight: Font.DemiBold
        }
    }

    // The ring while it works, with the square to stop it.
    Item {
        id: ring
        anchors.right: parent.right
        width: button.fullHeight
        height: width
        visible: button.working

        readonly property real r: (width - Look.ringWidth) / 2

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            // The track.
            ShapePath {
                strokeColor: Qt.rgba(button.accent.r, button.accent.g, button.accent.b, 0.2)
                strokeWidth: Look.ringWidth
                fillColor: "transparent"
                PathAngleArc {
                    centerX: ring.width / 2; centerY: ring.height / 2
                    radiusX: ring.r; radiusY: ring.r
                    startAngle: 0; sweepAngle: 360
                }
            }
            // How far it has got, from the top, clockwise; a quarter going round while
            // that is not known.
            ShapePath {
                strokeColor: button.accent
                strokeWidth: Look.ringWidth
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathAngleArc {
                    centerX: ring.width / 2; centerY: ring.height / 2
                    radiusX: ring.r; radiusY: ring.r
                    startAngle: button.progress >= 0 ? -90 : spin.angle - 90
                    sweepAngle: button.progress >= 0 ? Math.max(4, 360 * button.progress) : 90
                }
            }
        }
        Rectangle {
            anchors.centerIn: parent
            width: Math.round(ring.width * 0.3)
            height: width
            radius: 2
            color: button.accent
        }
        QtObject {
            id: spin
            property real angle: 0
        }
        NumberAnimation {
            target: spin
            property: "angle"
            from: 0
            to: 360
            duration: Motion.activityCycle
            loops: Animation.Infinite
            running: !Motion.reduced && button.working && button.progress < 0
        }
    }

    ActionArea {
        label: button.word
        id: press
        onClicked: button.act()
    }
}
