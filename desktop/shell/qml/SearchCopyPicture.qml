import QtQuick
import WaveOS.Design as D
import WaveOSShell

// What a copy looks like, in a box a page tall: a page for text, or the picture itself,
// framed as a file's is; and the app it was copied in, its icon small at the lower
// right, as the design's Clipboard marks every copy.
Item {


    // A page of text, as WaveOS draws a copy: white, a faint edge, grey lines of words
    // under a short first one.
    component Page: Item {
        width: Look.searchPageWidth
        height: Look.searchPageHeight

        Rectangle {
            anchors.fill: parent
            radius: 2
            color: "#ffffff"
            border.width: 1
            border.color: Qt.rgba(0, 0, 0, 0.14)
            antialiasing: true
        }
        Repeater {
            model: 7
            Rectangle {
                required property int index
                x: parent.width * 0.18
                y: parent.height * (0.17 + index * 0.1)
                width: parent.width * (index === 0 ? 0.4 : index === 6 ? 0.5 : 0.64)
                height: Math.max(1, parent.height * 0.035)
                color: Qt.rgba(0, 0, 0, 0.25)
            }
        }
    }

    id: copyPicture
    required property var host
    property string picture: ""
    property string app: ""
    readonly property var fromApp: app.length > 0 ? copyPicture.host.appOf(app + ".desktop") || copyPicture.host.appOf(app) : null
    // What of the box the picture covers.
    readonly property real shownWidth: still.visible ? still.paintedWidth : page.width
    readonly property real shownHeight: still.visible ? still.paintedHeight : page.height

    width: Look.searchPageHeight
    height: Look.searchPageHeight

    Page {
        id: page
        anchors.centerIn: parent
        visible: copyPicture.picture.length === 0
    }
    Rectangle {
        visible: still.visible
        anchors.centerIn: parent
        width: copyPicture.shownWidth + 2 * Look.searchPictureFrame
        height: copyPicture.shownHeight + 2 * Look.searchPictureFrame
        radius: 2
        color: "white"
        border.width: 0.5
        border.color: Qt.rgba(0, 0, 0, 0.18)
    }
    Image {
        id: still
        anchors.fill: parent
        anchors.margins: Look.searchPictureFrame
        visible: copyPicture.picture.length > 0 && status === Image.Ready
        source: copyPicture.picture
        fillMode: Image.PreserveAspectFit
        sourceSize: Qt.size(width * 2, height * 2)
        asynchronous: true
    }
    AppIcon {
        visible: copyPicture.fromApp !== null
        x: (parent.width + copyPicture.shownWidth) / 2 - width * 0.7
        y: (parent.height + copyPicture.shownHeight) / 2 - height * 0.7
        width: Look.searchOpenerBadge
        height: width
        name: visible ? copyPicture.fromApp.icon : ""
    }
}
