import QtQuick
import WaveOS.Design

// A line of explanation under a group, as Settings puts one: in the kit's secondary
// label colour and its form's subtitle type, in line with the names of the rows above it.
Text {
    width: parent ? parent.width : 0
    leftPadding: Tokens.formLooks.groupPadding[3]
    rightPadding: Tokens.formLooks.groupPadding[1]
    color: Tokens.colors[Tokens.formLooks.subtitle[0]]
    font.pixelSize: Tokens.formLooks.subtitleFont.size
    font.weight: Tokens.formLooks.subtitleFont.weight
    lineHeight: Tokens.formLooks.subtitleFont.lineHeight
    lineHeightMode: Text.FixedHeight
    wrapMode: Text.Wrap
}
