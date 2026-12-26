import QtQuick
import QtQuick.Window

// The wallpaper out of focus, behind a page or the bar. Each of those is drawn apart from
// the others, so each shows its own part of the one picture: placed by where it lies on
// the screen, which the installer fills, so that the parts meet without a seam.
Item {
    id: backdrop

    // How far down the screen this part starts.
    property real offset: 0

    clip: true

    Image {
        // Covering the screen, about its middle.
        readonly property real cover: Math.max(Screen.width / implicitWidth, Screen.height / implicitHeight)
        width: implicitWidth * cover
        height: implicitHeight * cover
        x: (Screen.width - width) / 2
        y: (Screen.height - height) / 2 - backdrop.offset
        source: "backdrop.jpg"
        asynchronous: false
    }
    Rectangle {
        anchors.fill: parent
        color: Look.backdropShade
    }
}
