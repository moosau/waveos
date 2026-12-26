import QtQuick
import WaveOS.Design
import WaveOSMusic

// Play and Shuffle on an album or playlist, as Music's: a grey capsule 130 by 36, its
// symbol and word in Music's red.
Rectangle {
    id: button

    property string text
    property string symbol
    // Its ink as wide as Music's: the triangle 10, the arrows 15.5.
    property real symbolSize: 16
    signal clicked()

    width: Look.bigButtonWidth
    height: Look.bigButtonHeight
    radius: height / 2
    color: Tokens.dark ? Qt.rgba(1, 1, 1, press.pressed ? 0.16 : 0.1) : (press.pressed ? Qt.darker(Look.buttonFillLight, 1.06) : Look.buttonFillLight)
    readonly property color ink: Tokens.dark ? Look.tintDark : Look.tint

    Row {
        anchors.centerIn: parent
        spacing: 2
        SymbolIcon {
            anchors.verticalCenter: parent.verticalCenter
            size: button.symbolSize
            source: Look.sym(button.symbol)
            color: button.ink
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: button.text
            color: button.ink
            font.pixelSize: Look.bigButtonFontSize
            font.weight: Font.DemiBold
        }
    }
    MouseArea {
        id: press
        anchors.fill: parent
        onClicked: button.clicked()
    }
}
