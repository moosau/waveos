import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSPasswords

// One of the sidebar's categories, as Passwords draws it: a rounded tile, white on the
// glass, with the category's symbol in white on a disc of its colour at the top left, the
// count at the top right and the name at the bottom left. The chosen one is filled with
// the accent, its words white and its symbol in the accent on a white disc.
T.AbstractButton {
    id: tile

    property string name
    property url symbol
    property color tint
    property int count: 0
    property bool chosen: false

    implicitWidth: Look.tileWidth
    implicitHeight: Look.tileHeight
    focusPolicy: Qt.NoFocus

    background: SquircleRect {
        radius: Look.tileRadius
        color: tile.chosen ? Tokens.colors.accent : Tokens.dark ? Look.tileDark : Look.tileLight
        opacity: tile.down && !tile.chosen ? 0.7 : 1
    }

    contentItem: Item {
        Rectangle {
            x: Look.tileDiscX - width / 2
            y: Look.tileDiscY - height / 2
            width: Look.tileDisc
            height: Look.tileDisc
            radius: width / 2
            color: tile.chosen ? "white" : tile.tint

            SymbolIcon {
                anchors.centerIn: parent
                size: Look.tileSymbol
                source: tile.symbol
                color: tile.chosen ? tile.tint : "white"
            }
        }
        Text {
            anchors.right: parent.right
            anchors.rightMargin: Look.tileCountInset
            y: Look.tileDiscY - height / 2
            text: tile.count
            color: tile.chosen ? Qt.rgba(1, 1, 1, 0.85) : Tokens.colors.labelsSecondary
            font.pixelSize: Look.tileFontSize
            font.features: { "tnum": 1 }
        }
        Text {
            x: Look.tileTextInset
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Look.tileNameBottom - 3
            text: tile.name
            color: tile.chosen ? "white" : Tokens.colors.labelsPrimary
            font.pixelSize: Look.tileFontSize
        }
    }
}
