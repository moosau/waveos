import QtQuick
import QtQuick.Effects

// An app's icon as the shell shows it, in Search and the Applications view: the
// picture, and under it the shadow every app's tile casts (as the Dock's, DockItem.qml):
// straight down, a little blurred, in proportion to the icon (3 below a tile of 40).
// Every app icon is a rounded tile filling its picture (system/icons/waveos-app-icons), so
// the shadow is that tile's shape.
Item {
    id: icon

    // An icon name from the theme, or empty for none.
    property string name

    // The tile's corner, as a share of its side.
    readonly property real cornerShare: 0.225

    RectangularShadow {
        anchors.fill: parent
        visible: icon.name !== ""
        offset.x: 0
        offset.y: Math.max(1, icon.width * 0.075)
        blur: icon.width * 0.15
        radius: icon.width * icon.cornerShare
        color: Qt.rgba(0, 0, 0, 0.28)
    }
    Image {
        anchors.fill: parent
        // A hidden delegate may still have a name while its size is zero.
        sourceSize: Qt.size(Math.max(1, Math.ceil(icon.width * 2)), Math.max(1, Math.ceil(icon.height * 2)))
        source: icon.name !== "" && icon.width > 0 && icon.height > 0 ? "image://icon/" + icon.name : ""
    }
}
