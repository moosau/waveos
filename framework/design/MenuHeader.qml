import QtQuick
import QtQuick.Templates as T
import WaveOS.Design

// A heading inside a menu, over the items it names: the kit's Header, small bold grey
// type, set in from the menu's edge by the kit's Menu insets (Metrics.menuInsetLeftHeader,
// menuInsetTopHeader, menuInsetBottomHeader). It cannot be chosen.
T.Control {
    id: control

    property string text
    property int controlSize: Design.Medium
    property bool dark: Tokens.dark

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property Metrics metrics: Tokens.metrics(controlSize)
    readonly property var look: Tokens.menuLooks

    implicitWidth: leftPadding + implicitContentWidth + rightPadding
    implicitHeight: topPadding + implicitContentHeight + bottomPadding
    // Set in from the row's start, which is where the menu's padding ends.
    leftPadding: metrics.menuInsetLeftHeader
    topPadding: metrics.menuInsetTopHeader
    bottomPadding: metrics.menuInsetBottomHeader
    rightPadding: 0

    font.pixelSize: look.headerFont.size
    font.weight: look.headerFont.weight

    contentItem: Text {
        text: control.text
        font: control.font
        color: control.colors[control.look.header[0]]
        opacity: control.look.header[1]
        elide: Text.ElideRight
    }
}
