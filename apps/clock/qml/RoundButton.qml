import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSClock

// The Stopwatch's and Timers' round buttons: a disc tinted with the button's colour, its
// name in that colour (Start in green, Stop in red, Pause in orange), or grey for Lap,
// Reset and Cancel; a thin ring inside its edge, and darker while held.
T.AbstractButton {
    id: control

    property color tint: "transparent"
    readonly property bool neutral: tint.a === 0

    implicitWidth: Look.roundButton
    implicitHeight: Look.roundButton
    focusPolicy: Qt.NoFocus

    background: Rectangle {
        radius: width / 2
        color: control.neutral
            ? Qt.rgba(Tokens.colors.controlFill.r, Tokens.colors.controlFill.g, Tokens.colors.controlFill.b, Tokens.dark ? 0.16 : 0.08)
            : Qt.rgba(control.tint.r, control.tint.g, control.tint.b, Tokens.dark ? 0.24 : 0.18)
        opacity: control.enabled ? 1 : 0.5
        Rectangle {
            anchors.fill: parent
            anchors.margins: 3
            radius: width / 2
            color: control.down ? Qt.rgba(0, 0, 0, 0.12) : "transparent"
            border.width: 1.5
            border.color: Tokens.dark ? Qt.rgba(0, 0, 0, 0.6) : Qt.rgba(1, 1, 1, 0.8)
        }
    }
    contentItem: Text {
        text: control.text
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        color: control.neutral ? Tokens.colors.labelsPrimary : control.tint
        opacity: control.enabled ? 1 : 0.5
        font.pixelSize: Tokens.title3Regular.pixelSize
        font.weight: Font.Medium
    }
}
