import QtQuick
import QtQuick.Effects
import WaveOS.Design as D
import WaveOSShell

// The picture at the top left of a dialog, where the design's alert has its app icon: a
// rounded tile of the accent colour, with whatever is put in it drawn in white in its
// middle, in the room and with the shadow the design gives the icon.
Item {
    id: mark

    default property alias content: tile.data

    readonly property var look: D.Tokens.alertLooks

    x: look.iconPadding[3]
    width: look.iconSize
    height: look.iconSize

    Rectangle {
        id: tile
        anchors.centerIn: parent
        width: Look.dialogMarkTile
        height: width
        radius: width * 0.225
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.lighter(D.Tokens.colors.accent, 1.25) }
            GradientStop { position: 1; color: D.Tokens.colors.accent }
        }
        layer.enabled: true
        layer.effect: MultiEffect {
            readonly property var drop: mark.look.iconShadow[0]
            shadowEnabled: true
            shadowColor: drop.color
            shadowHorizontalOffset: drop.x
            shadowVerticalOffset: drop.y
            blurMax: Math.ceil(drop.blur)
            shadowBlur: 1
        }
    }
}
