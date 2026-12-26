import QtQuick

// One page of the installer, laid out as every page is: the wallpaper out of focus, and
// in the middle of it a panel with a picture, a title and a line under it at the top,
// and below them whatever the page is about.
Item {
    id: page

    property string title: ""
    property string subtitle: ""
    // The picture: a file beside this one. A page with none has no picture.
    property string picture: ""
    default property alias content: body.data

    Backdrop {
        anchors.fill: parent
    }

    Rectangle {
        id: panel
        anchors.centerIn: parent
        width: Math.min(Look.panelWidth, parent.width - 40)
        height: Math.min(Look.panelHeight, parent.height - 40)
        radius: Look.panelRadius
        color: Look.panel
        border.width: 1
        border.color: Look.panelBorder

        Column {
            id: head
            anchors {
                top: parent.top
                topMargin: Look.panelPadding
                horizontalCenter: parent.horizontalCenter
            }
            width: parent.width - 2 * Look.panelPadding
            spacing: 10

            Image {
                visible: page.picture.length > 0
                anchors.horizontalCenter: parent.horizontalCenter
                width: Look.badgeSize
                height: Look.badgeSize
                sourceSize: Qt.size(width * 2, height * 2)
                source: page.picture
            }
            Item {
                width: 1
                height: page.picture.length > 0 ? 6 : 0
            }
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: page.title
                color: Look.text
                font.pixelSize: Look.titleSize
                font.weight: Font.Bold
            }
            Text {
                visible: page.subtitle.length > 0
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(parent.width, 560)
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                lineHeight: 1.25
                text: page.subtitle
                color: Look.textDim
                font.pixelSize: Look.subtitleSize
            }
        }

        Item {
            id: body
            anchors {
                top: head.bottom
                topMargin: 26
                bottom: parent.bottom
                bottomMargin: Look.panelPadding
                left: parent.left
                leftMargin: Look.panelPadding
                right: parent.right
                rightMargin: Look.panelPadding
            }
        }
    }
}
