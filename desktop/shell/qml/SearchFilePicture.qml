import QtQuick
import WaveOS.Design as D
import WaveOSShell

// A file's picture: what it looks like where there is a picture of it, else the
// icon of its kind.
Item {
    id: filePicture
    required property var host
    property string icon
    property string preview
    // The launcher entry of the app it opens in: its icon, small, at the picture's
    // lower right, as the design marks every file in Files' grid.
    property string opener: ""
    readonly property var openerApp: opener.length > 0 ? filePicture.host.appOf(opener) : null
    // What of its square the picture covers: a wide one only a band across it.
    readonly property real shownWidth: thumb.visible ? thumb.paintedWidth : width
    readonly property real shownHeight: thumb.visible ? thumb.paintedHeight : height

    // A picture of the file lies on a thin white frame with a faint edge, as Files
    // draws one, so that a wide picture reads as a picture and not as a strip.
    Rectangle {
        visible: thumb.visible && filePicture.width >= Look.searchFileIcon
        anchors.centerIn: parent
        width: filePicture.shownWidth + 2 * Look.searchPictureFrame
        height: filePicture.shownHeight + 2 * Look.searchPictureFrame
        radius: 2
        color: "white"
        border.width: 0.5
        border.color: Qt.rgba(0, 0, 0, 0.18)
    }
    Image {
        id: thumb
        anchors.fill: parent
        visible: status === Image.Ready
        source: filePicture.width > 0 ? filePicture.preview : ""
        fillMode: Image.PreserveAspectFit
        sourceSize: Qt.size(filePicture.width * 2, filePicture.height * 2)
        asynchronous: true
    }
    Image {
        anchors.fill: parent
        visible: !thumb.visible
        source: filePicture.icon.length > 0 && filePicture.width > 0 ? "image://icon/" + filePicture.icon : ""
        sourceSize: Qt.size(filePicture.width * 2, filePicture.height * 2)
    }
    AppIcon {
        visible: filePicture.openerApp !== null && filePicture.width >= Look.searchFileIcon
        // At the lower right of what is drawn, a little over its edge.
        x: (parent.width + filePicture.shownWidth) / 2 - width * 0.75
        y: (parent.height + filePicture.shownHeight) / 2 - height * 0.75
        width: Look.searchOpenerBadge
        height: width
        name: visible ? filePicture.openerApp.icon : ""
    }
}
