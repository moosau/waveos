import QtQuick
import WaveOS.Kit

// One Dock tile: rounded app icon, running indicator dot, hover magnification
// and launch bounce. Size is driven by Prefs.dockSize.
Item {
    id: root

    property var app: ({})
    property var windows: []
    property real magnify: 1.0
    property real iconSize: 52
    property bool vertical: false
    property bool showIndicator: true
    property bool running: windows && windows.length > 0
    property bool active: {
        const list = windows || [];
        for (let i = 0; i < list.length; ++i)
            if (list[i].active) return true;
        return false;
    }
    property real bounceOffset: 0
    property string tooltip: app.name || ""

    signal clicked()
    signal hoveredChanged(bool hovered)

    width: iconSize
    height: iconSize + 10

    Item {
        id: iconWrap
        width: root.iconSize
        height: root.iconSize
        anchors.horizontalCenter: parent.horizontalCenter
        y: (root.vertical ? 0 : -Math.max(0, (root.magnify - 1.0) * root.iconSize * 0.46)) - root.bounceOffset
        scale: root.magnify
        transformOrigin: Item.Bottom

        Behavior on scale {
            NumberAnimation {
                duration: 170
                easing.type: Easing.OutBack
                easing.overshoot: KitTokens.reducedMotion ? 0 : 1.05
            }
        }
        Behavior on y {
            NumberAnimation {
                duration: 170
                easing.type: Easing.OutBack
                easing.overshoot: KitTokens.reducedMotion ? 0 : 1.05
            }
        }

        Image {
            anchors.fill: parent
            source: "image://waveos/" + ((root.app && root.app.icon) ? root.app.icon : "application-x-executable")
            sourceSize.width: Math.ceil(root.iconSize * 2)
            sourceSize.height: Math.ceil(root.iconSize * 2)
            fillMode: Image.PreserveAspectFit
            smooth: true
            asynchronous: true
        }
    }

    // Running / active indicator dot
    Rectangle {
        visible: root.running && root.showIndicator
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.iconSize + 3
        width: 4
        height: 4
        radius: 2
        color: KitTokens.textPrimary
        opacity: root.active ? 0.92 : 0.5
        Behavior on opacity { NumberAnimation { duration: KitTokens.motionInstant } }
    }

    HoverHandler {
        id: hover
        cursorShape: Qt.PointingHandCursor
        onHoveredChanged: root.hoveredChanged(hovered)
    }
    TapHandler {
        onTapped: root.clicked()
    }

    SequentialAnimation {
        id: bounceAnim
        NumberAnimation { target: root; property: "bounceOffset"; from: 0; to: 9; duration: 170; easing.type: Easing.OutQuad }
        NumberAnimation { target: root; property: "bounceOffset"; from: 9; to: 0; duration: 420; easing.type: Easing.OutBounce }
    }

    function bounce() {
        bounceAnim.restart();
    }
}
