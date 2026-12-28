import QtQuick
import QtQuick.Shapes
import WaveOS.Design
import WaveOSPasswords

// A verification code as it is now, in two groups of three (or four) digits, with a ring
// at its left that empties as the code's time runs out; a click copies it.
Row {
    id: view

    property string link
    property real now: Date.now()

    readonly property int period: Keyring.codePeriod(link)
    readonly property string code: Keyring.codeAt(link, now)
    readonly property real remaining: period - (now / 1000) % period
    property bool copied: false

    spacing: 8

    Timer {
        interval: 250
        running: view.visible && view.link !== ""
        repeat: true
        onTriggered: view.now = Date.now()
    }

    Shape {
        width: 14
        height: 14
        anchors.verticalCenter: parent.verticalCenter
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeWidth: 2
            strokeColor: Qt.rgba(Tokens.colors.labelsSecondary.r, Tokens.colors.labelsSecondary.g, Tokens.colors.labelsSecondary.b, 0.25)
            fillColor: "transparent"
            PathAngleArc { centerX: 7; centerY: 7; radiusX: 6; radiusY: 6; startAngle: 0; sweepAngle: 360 }
        }
        ShapePath {
            strokeWidth: 2
            capStyle: ShapePath.RoundCap
            // Red for the last five seconds, as Passwords warns.
            strokeColor: view.remaining <= 5 ? Tokens.colors.accentsRed : Tokens.colors.accentLabel
            fillColor: "transparent"
            PathAngleArc { centerX: 7; centerY: 7; radiusX: 6; radiusY: 6; startAngle: -90; sweepAngle: 360 * view.remaining / view.period }
        }
    }

    Text {
        anchors.verticalCenter: parent.verticalCenter
        text: view.copied ? "Copied" : view.code.length === 8 ? view.code.slice(0, 4) + " " + view.code.slice(4)
                                                           : view.code.slice(0, 3) + " " + view.code.slice(3)
        color: view.copied ? Tokens.colors.accentLabel : view.remaining <= 5 ? Tokens.colors.accentsRed : Tokens.colors.labelsPrimary
        font.pixelSize: Tokens.title3Regular.pixelSize
        font.weight: Font.DemiBold
        font.features: { "tnum": 1 }

        TapHandler {
            onTapped: {
                Keyring.copy(view.code);
                view.copied = true;
                copiedTimer.restart();
            }
        }
        HoverHandler {
            cursorShape: Qt.PointingHandCursor
        }
        Timer {
            id: copiedTimer
            interval: 1200
            onTriggered: view.copied = false
        }
    }
}
