import QtQuick
import WaveOS.Design

// The title over a group of a list's rows: the kit's Group Title, small semibold grey
// type with room above it, set in to where the rows' labels start.
Text {
    id: title

    property bool dark: Tokens.dark

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property var look: Tokens.listLooks.groupTitle

    topPadding: look.padding[0]
    rightPadding: look.padding[1]
    bottomPadding: look.padding[2]
    leftPadding: look.padding[3]
    color: colors[look.label[0]]
    opacity: look.label[1]
    font.pixelSize: look.font.size
    font.weight: look.font.weight
    lineHeight: look.font.lineHeight
    lineHeightMode: Text.FixedHeight
    elide: Text.ElideRight
}
