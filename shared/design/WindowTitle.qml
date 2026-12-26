import QtQuick
import WaveOS.Design

// A window's title in its title bar or toolbar: the kit's Window Title / Standard, the
// title in bold with, if it has them, a symbol before it and a subtitle under it (a
// document's "Edited", a folder's item count). Over a subtitle the title is smaller, 13 for
// 15, as WaveOS sets it.
Column {
    id: title

    property string text
    property string subtitle
    // A symbol before the title (a document's or folder's icon), in one colour.
    property url symbolSource
    property bool dark: Tokens.dark

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property var look: Tokens.windowLooks.titleBar
    readonly property var titleFont: subtitle !== "" ? look.titleFontOverSubtitle : look.titleFont

    function tint(pair) {
        const c = colors[pair[0]];
        return Qt.rgba(c.r, c.g, c.b, c.a * pair[1]);
    }

    spacing: look.titleSpacing

    Row {
        spacing: title.look.symbolSpacing

        SymbolIcon {
            anchors.verticalCenter: parent.verticalCenter
            width: title.titleFont.size
            height: width
            source: title.symbolSource
            color: title.tint(title.look.symbol)
        }
        Text {
            text: title.text
            color: title.tint(title.look.title)
            font.pixelSize: title.titleFont.size
            font.weight: title.titleFont.weight
            lineHeight: title.titleFont.lineHeight
            lineHeightMode: Text.FixedHeight
            elide: Text.ElideRight
        }
    }
    Text {
        visible: title.subtitle !== ""
        text: title.subtitle
        color: title.tint(title.look.subtitle)
        font.pixelSize: title.look.subtitleFont.size
        font.weight: title.look.subtitleFont.weight
        elide: Text.ElideRight
    }
}
