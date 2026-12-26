import QtQuick
import WaveOS.Design
import WaveOSSettings

// The box at the top of a pane that is a list of other pages, as WaveOS opens General:
// the pane's icon, large, in the middle; its name under it, large and bold; and a line or
// two about the pane under that, in the middle. Put it in a Group of its own. While it is
// in sight the toolbar shows no name (Pane.hero).
Item {
    id: hero

    property string title
    property string description
    property url iconSource
    property string iconColorName: "graysGray"

    width: parent ? parent.width : 0
    height: Math.max(Look.heroHeight, words.y + words.implicitHeight + Look.heroBottom)

    // The kit's large icon tile, drawn at the size of General's icon: its corners, gloss
    // and symbol grown with it.
    Item {
        id: tile
        readonly property var look: Tokens.formLooks.icons.large
        readonly property real grown: Look.heroIcon / look.size

        anchors.horizontalCenter: parent.horizontalCenter
        y: Look.heroIconTop
        width: Look.heroIcon
        height: Look.heroIcon

        KitShadow {
            anchors.fill: parent
            shadows: tile.look.shadow
            radius: tile.look.radius * tile.grown
        }
        SquircleRect {
            anchors.fill: parent
            radius: tile.look.radius * tile.grown
            color: Tokens.colors[hero.iconColorName]
        }
        SquircleRect {
            anchors.fill: parent
            radius: tile.look.radius * tile.grown
            color: Qt.rgba(1, 1, 1, tile.look.gloss[0])
            bottomColor: Qt.rgba(1, 1, 1, tile.look.gloss[1])
        }
        SymbolIcon {
            anchors.centerIn: parent
            width: Math.round(tile.look.symbolFont.size * 1.5 * tile.grown)
            height: width
            source: hero.iconSource
            color: Tokens.colors[tile.look.symbol[0]]
        }
    }

    Column {
        id: words
        anchors.horizontalCenter: parent.horizontalCenter
        y: tile.y + tile.height + Look.heroTitleGap
        width: Math.min(parent.width, Look.heroTextWidth)

        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: hero.title
            color: Tokens.colors.labelsPrimary
            font: Tokens.title1Emphasized
            lineHeight: Tokens.title1EmphasizedLineHeight
            lineHeightMode: Text.FixedHeight
        }
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: hero.description
            color: Tokens.colors.labelsSecondary
            font: Tokens.bodyRegular
            lineHeight: Look.heroLineHeight
            lineHeightMode: Text.FixedHeight
        }
    }
}
