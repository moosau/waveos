import QtQuick
import WaveOS.Design
import WaveOSPhotos

// The toolbar's title, as Photos has it at the left of its toolbar: the collection's name in
// bold, and under it what it spans ("Apr 13, 2021–May 20, 2025") or the photo's time.
Column {
    id: block

    property string title
    property string subtitle
    // Over a photo, white with a shadow, as Photos' title over its pictures.
    property bool overContent: false

    readonly property color ink: Tokens.dark ? Tokens.colors.graysWhite : Tokens.colors.graysBlack

    spacing: 1

    Text {
        width: Math.min(implicitWidth, block.width > 0 ? block.width : implicitWidth)
        text: block.title
        elide: Text.ElideRight
        color: Qt.rgba(block.ink.r, block.ink.g, block.ink.b, Look.titleInk)
        font.pixelSize: Look.titleSize
        font.weight: Font.Bold
        font.letterSpacing: Tokens.textSpacing(Look.titleSize)
    }
    Text {
        width: Math.min(implicitWidth, block.width > 0 ? block.width : implicitWidth)
        visible: text !== ""
        text: block.subtitle
        elide: Text.ElideRight
        color: Tokens.colors.labelsSecondary
        font.pixelSize: Look.subtitleSize
        font.weight: Font.Medium
        font.letterSpacing: Tokens.textSpacing(Look.subtitleSize)
    }
}
