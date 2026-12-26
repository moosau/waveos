import QtQuick
import QtQuick.Templates as T
import WaveOS.Design

// A notification banner: the kit's Notification, on Medium Liquid Wave, with the app's
// icon, a bold title, the message, and when it came; and a picture at the end if it has
// one. It is a button: pressing it is opening the notification.
//
//     Notification {
//         icon.source: "file:///usr/share/icons/.../mail.svg"
//         title: "Elit Dapibus Ligula Sit"
//         text: "Maecenas faucibus mollis interdum."
//         time: "now"
//     }
T.AbstractButton {
    id: control

    property string title
    property string time
    // A picture of the notification's own (a photo, a contact), at the end.
    property url imageSource
    property bool dark: Tokens.dark
    // How many lines of the message show before it is cut short: two in the kit's
    // banner, up to four in WaveOS's own.
    property int bodyLines: 2
    // The message's few tags (bold, italic, links), as notifications may send them.
    property int textFormat: Text.PlainText

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property var look: Tokens.notificationLooks

    function tint(pair) {
        const c = colors[pair[0]];
        return Qt.rgba(c.r, c.g, c.b, c.a * pair[1]);
    }

    implicitWidth: look.width
    implicitHeight: topPadding + implicitContentHeight + bottomPadding
    topPadding: look.padding[0]
    rightPadding: look.padding[1]
    bottomPadding: look.padding[2]
    leftPadding: look.padding[3]
    spacing: look.spacing

    contentItem: Row {
        spacing: control.spacing

        Image {
            width: control.look.iconSize
            height: control.look.iconSize
            source: control.icon.source
            sourceSize: Qt.size(width * 2, height * 2)
            fillMode: Image.PreserveAspectFit
        }

        Column {
            id: words

            width: control.availableWidth - control.look.iconSize - end.width - 2 * control.spacing

            Text {
                width: parent.width
                text: control.title
                visible: text !== ""
                elide: Text.ElideRight
                color: control.tint(control.look.title)
                font.pixelSize: control.look.titleFont.size
                font.weight: control.look.titleFont.weight
                font.letterSpacing: control.look.titleFont.tracking
                lineHeight: control.look.titleFont.lineHeight
                lineHeightMode: Text.FixedHeight
            }
            Text {
                width: parent.width
                text: control.text
                visible: text !== ""
                textFormat: control.textFormat
                maximumLineCount: control.bodyLines
                wrapMode: Text.Wrap
                elide: Text.ElideRight
                color: control.tint(control.look.body)
                font.pixelSize: control.look.bodyFont.size
                font.weight: control.look.bodyFont.weight
                font.letterSpacing: control.look.bodyFont.tracking
                lineHeight: control.look.bodyFont.lineHeight
                lineHeightMode: Text.FixedHeight
            }
        }

        Column {
            id: end

            spacing: control.look.endSpacing

            Text {
                anchors.right: parent.right
                text: control.time
                color: control.tint(control.look.time)
                font.pixelSize: control.look.timeFont.size
                font.weight: control.look.timeFont.weight
                lineHeight: control.look.timeFont.lineHeight
                lineHeightMode: Text.FixedHeight
            }
            Image {
                anchors.right: parent.right
                visible: control.imageSource.toString() !== ""
                width: control.look.iconSize
                height: control.look.iconSize
                source: control.imageSource
                sourceSize: Qt.size(width * 2, height * 2)
                fillMode: Image.PreserveAspectCrop
            }
        }
    }

    background: LiquidWave {
        size: LiquidWave.Medium
        dark: control.dark
        radius: control.look.radius
    }
}
