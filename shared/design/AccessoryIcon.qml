import QtQuick
import WaveOS.Design

// The coloured tile with a white symbol at the start of a settings row: the kit's _Left
// Accessory Icons, at 20 points (Small) or 26 (Large), in one of the kit's accent colours,
// lit from the top and with a faint shadow. The symbol is the program's.
Item {
    id: tile

    enum Size {
        Small,
        Large
    }

    property int size: AccessoryIcon.Small
    property url source
    // A colour of Palette by name ("accentsBlue", "accentsOrange", ...), or any colour.
    property string colorName: "accentsBlue"
    property color color: colors[colorName]
    property bool dark: Tokens.dark

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property var look: Tokens.formLooks.icons[size === AccessoryIcon.Large ? "large" : "small"]

    implicitWidth: look.size
    implicitHeight: look.size

    KitShadow {
        anchors.fill: parent
        shadows: tile.look.shadow
        radius: tile.look.radius
    }
    SquircleRect {
        anchors.fill: parent
        radius: tile.look.radius
        color: tile.color
    }
    SquircleRect {
        anchors.fill: parent
        radius: tile.look.radius
        color: Qt.rgba(1, 1, 1, tile.look.gloss[0])
        bottomColor: Qt.rgba(1, 1, 1, tile.look.gloss[1])
    }
    // A black tile (Appearance, Lock Screen) would vanish on a dark sidebar: in Dark it has
    // a lighter edge, as WaveOS draws it.
    SquircleRect {
        anchors.fill: parent
        visible: tile.dark && 0.2126 * tile.color.r + 0.7152 * tile.color.g + 0.0722 * tile.color.b < 0.2
        radius: tile.look.radius
        color: "transparent"
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.22)
    }
    // A symbol's square at its type's size is about one and a half times the size.
    SymbolIcon {
        anchors.centerIn: parent
        width: Math.round(tile.look.symbolFont.size * 1.5)
        height: width
        source: tile.source
        color: tile.colors[tile.look.symbol[0]]
    }
}
