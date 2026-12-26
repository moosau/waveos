import QtQuick
import QtQuick.Effects
import WaveOS.Design
import WaveOSStore

// A picture from the internet in a box with round corners: an app's screenshot, cut to
// fill the box. Until it has come it is a faint grey; it shows when it has (Look.fadeIn).
// An app with no screenshot, or one that cannot be had, shows its icon large on a deep
// panel instead (Look.artPanel), as the Store's cards of art do: never an empty box.
Item {
    id: shot

    property string source
    property real radius: Look.shotRadius
    property bool edge: true
    // The app's icon, for when there is no picture.
    property string icon
    readonly property bool ready: picture.status === Image.Ready
    readonly property bool missing: source === "" || picture.status === Image.Error

    // The faint grey until the picture comes.
    SquircleRect {
        anchors.fill: parent
        radius: shot.radius
        color: Tokens.colors.fillsOpaqueQuaternary
    }
    // The shape the picture is cut to (only its coverage is read).
    SquircleRect {
        id: mask
        anchors.fill: parent
        radius: shot.radius
        color: "black"
        visible: false
        layer.enabled: true
    }
    Image {
        id: picture
        anchors.fill: parent
        visible: false
        source: shot.source
        sourceSize.width: Math.min(1248, shot.width * 2)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: true
    }
    // No picture: the icon on the panel.
    SquircleRect {
        anchors.fill: parent
        visible: shot.missing
        radius: shot.radius
        color: Tokens.dark ? Look.artPanelDark : Look.artPanel

        AppIcon {
            anchors.centerIn: parent
            visible: shot.icon !== ""
            size: Math.round(Math.min(parent.width, parent.height) * Look.artIcon)
            source: shot.icon
        }
    }
    MultiEffect {
        anchors.fill: parent
        source: picture
        maskEnabled: true
        maskSource: mask
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1
        opacity: shot.ready ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Look.fadeIn } }
    }
    SquircleRect {
        anchors.fill: parent
        visible: shot.edge
        radius: shot.radius
        color: "transparent"
        border.width: 1
        border.color: Qt.rgba(0, 0, 0, Tokens.dark ? 0 : 0.06)
    }
}
