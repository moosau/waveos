import QtQuick
import QtQuick.Shapes
import QtQuick.Templates as T
import WaveOS.Design

// One of the format bar's two colour wells: a rounded swatch of the text's colour, or of its
// background, as tall as the pop-ups beside it, with a hairline round it (WaveOS.Design's
// ColorWell is the kit's round well, which TextEdit's format bar does not have). With `none`
// it shows "no colour" as a background is shown: white, an A on it struck through in red.
T.AbstractButton {
    id: control

    property color color: "black"
    property bool none: false
    property int controlSize: Design.Small
    property bool dark: Tokens.dark
    property bool windowActive: Tokens.alwaysActive || Window.active

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property Metrics metrics: Tokens.metrics(controlSize)
    readonly property var look: Tokens.popUpButtonLooks[!enabled ? "popUp.disabled" : down ? "popUp.clicked" : "popUp.idle"]

    implicitWidth: Look.wellWidth
    implicitHeight: metrics.globalHeight
    focusPolicy: Qt.TabFocus
    opacity: enabled ? 1 : 0.5

    background: Item {
        Item {
            id: swatch

            anchors.fill: parent

            // The swatch, with a hairline round it: darker round a colour (black at 32%,
            // measured), fainter round "no colour" (black at 10%). The hairline lies over the
            // colour: as the swatch's own border it would let the window through, a grey ring
            // round black, which has none.
            Rectangle {
                anchors.fill: parent
                radius: control.metrics.buttonRadius
                color: control.none ? control.colors.graysWhite : control.color
            }
            Rectangle {
                anchors.fill: parent
                radius: control.metrics.buttonRadius
                color: "transparent"
                border.width: 1
                border.color: Qt.rgba(control.colors.controlFill.r, control.colors.controlFill.g, control.colors.controlFill.b,
                                      control.none ? 0.1 : 0.32)
            }
            Text {
                anchors.centerIn: parent
                visible: control.none
                text: "A"
                color: Tokens.lightColors.labelsSecondary
                font.pixelSize: 11
            }
            Shape {
                anchors.fill: parent
                visible: control.none
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: control.colors.accentsRed
                    strokeWidth: 1.25
                    fillColor: "transparent"
                    startX: swatch.width * 0.25
                    startY: swatch.height * 0.75
                    PathLine { x: swatch.width * 0.75; y: swatch.height * 0.25 }
                }
            }
        }

        // Held: the pressed look's darker backing over the swatch.
        Rectangle {
            anchors.fill: parent
            radius: control.metrics.buttonRadius
            visible: control.down
            color: control.colors.controlFill
            opacity: 0.1
        }

        FocusRing {
            anchors.fill: parent
            visible: control.visualFocus
            radius: control.metrics.buttonRadius
            color: control.colors.accent
        }
    }
}
