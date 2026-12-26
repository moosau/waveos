import QtQuick
import WaveOS.Design
import WaveOSStore

// Text cut to a few lines with "more" in the accent at the right of the last, as the App
// Store shows release notes and descriptions; "more" shows the rest.
Item {
    id: more

    property string text
    property int lines: 2
    property int lineHeight: Look.notesLine
    property int fontSize: Look.notesSize
    property bool styled: false
    property bool expanded: false
    readonly property bool cut: !expanded && body.implicitHeight > lines * lineHeight + 2

    implicitHeight: expanded ? body.implicitHeight : Math.min(body.implicitHeight, lines * lineHeight)
    clip: true

    Text {
        id: body
        width: parent.width
        text: more.text
        textFormat: more.styled ? Text.StyledText : Text.PlainText
        wrapMode: Text.Wrap
        lineHeightMode: Text.FixedHeight
        lineHeight: more.lineHeight
        color: Tokens.colors.labelsPrimary
        font.pixelSize: more.fontSize
        font.letterSpacing: Tokens.textSpacing(more.fontSize)
        onLinkActivated: (link) => store.openUrl(link)
    }

    // "more", over the end of the last line, the line's end fading out under it.
    Row {
        visible: more.cut
        anchors.right: parent.right
        y: (more.lines - 1) * more.lineHeight
        height: more.lineHeight

        Rectangle {
            width: 36
            height: parent.height
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: 1; color: Tokens.colors.windowBackground }
            }
        }
        Rectangle {
            width: moreWord.implicitWidth + 4
            height: parent.height
            color: Tokens.colors.windowBackground

            Text {
                id: moreWord
                anchors.right: parent.right
                height: parent.height
                verticalAlignment: Text.AlignVCenter
                text: "more"
                color: Tokens.colors.accent
                font.pixelSize: more.fontSize
                font.letterSpacing: Tokens.textSpacing(more.fontSize)
            }
            MouseArea {
                anchors.fill: parent
                onClicked: more.expanded = true
            }
        }
    }
}
