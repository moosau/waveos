import QtQuick
import WaveOS.Design as Kit
import QtQuick.Effects
import WaveOSShell
import org.kde.kirigami.primitives as Kirigami

// One icon in the Dock: an app's tile, or one of the pictures that fill their square (the
// folder and the Trash). It is given its number along the Dock and works out its place and
// size from it (DockZoom.js); the Dock itself watches the pointer (Dock.qml).
Item {
    id: item

    required property var dock
    // Its number among the icons, from the Dock's start.
    required property int place
    property string title
    // A picture's address, or an icon as the list of windows gives it.
    property var picture
    // The picture has its own margins and fills the square; an app's tile does not, and
    // casts a shadow.
    property bool fills: false
    property bool running: false
    property bool bouncing: false
    // {count, countVisible, progress, progressVisible}
    property var badge: ({})
    // What is drawn in place of the picture (a stack's pile).
    property Component face: null
    property bool pressed: false
    // While it is dragged along the Dock: how far from its place, along it and away from it.
    property real dragAlong: 0
    property real dragAcross: 0
    // The icon's square, for the window manager: where its window goes when put away.
    readonly property Item square: box

    readonly property real start: dock.placeStart(place)
    readonly property real size: dock.placeEnd(place) - start
    readonly property real zoom: size / dock.tile

    x: dock.vertical ? 0 : start
    y: dock.vertical ? start : 0
    width: dock.vertical ? parent.width : size
    height: dock.vertical ? size : parent.height
    z: dragAlong !== 0 || dragAcross !== 0 ? 5 : 0

    Item {
        id: box

        property real hop: 0
        readonly property real across: item.dock.iconOffset + hop + item.dragAcross

        width: item.size
        height: item.size
        x: item.dock.edge === "left" ? across : item.dock.edge === "right" ? item.width - across - width : item.dragAlong
        y: item.dock.vertical ? item.dragAlong : item.height - across - height

        // WaveOS's share of the square for an app's tile: 824 of 1024.
        readonly property real tile: item.fills ? width : width * 824 / 1024

        RectangularShadow {
            anchors.centerIn: parent
            visible: !item.fills && item.face === null
            width: box.tile
            height: box.tile
            offset.x: 0
            offset.y: Math.max(1, box.tile * 0.075)
            blur: box.tile * 0.15
            radius: box.tile * 0.225
            color: Qt.rgba(0, 0, 0, 0.28)
        }
        // Drawn once at twice its resting size and scaled, so that it is not loaded again
        // at every step of the magnification.
        Item {
            id: drawing

            readonly property real side: item.dock.tile * 2

            anchors.centerIn: parent
            width: side
            height: side
            scale: box.tile / side
            readonly property bool styled: item.face === null && !item.fills &&
                (Look.tintedIcons || Look.clearIcons || Look.darkIcons)
            layer.enabled: item.pressed || styled
            opacity: styled && Look.clearIcons ? 0.80 : 1
            layer.effect: MultiEffect {
                saturation: drawing.styled && Look.clearIcons ? -1 : 0
                colorization: drawing.styled && Look.tintedIcons ? 0.92 : 0
                colorizationColor: Look.iconTint
                brightness: item.pressed ? -0.22 : drawing.styled && Look.darkIcons ? -0.09 : 0
            }

            Kirigami.Icon {
                anchors.fill: parent
                visible: item.face === null
                source: item.picture
                smooth: true
            }
            Loader {
                anchors.fill: parent
                active: item.face !== null
                sourceComponent: item.face
            }
        }

        // How far along a download or a copy is: a dial that fills like a pie.
        Canvas {
            id: dial

            readonly property real progress: item.badge.progress ?? 0

            anchors.centerIn: parent
            width: box.tile * 0.5
            height: width
            visible: item.badge.progressVisible === true
            onProgressChanged: requestPaint()
            onWidthChanged: requestPaint()
            onVisibleChanged: requestPaint()
            onPaint: {
                const c = getContext("2d");
                const r = width / 2;
                c.reset();
                c.fillStyle = "rgba(0, 0, 0, 0.45)";
                c.beginPath();
                c.arc(r, r, r, 0, 2 * Math.PI);
                c.fill();
                c.fillStyle = "white";
                c.beginPath();
                c.moveTo(r, r);
                c.arc(r, r, r * 0.8, -Math.PI / 2, -Math.PI / 2 + 2 * Math.PI * progress);
                c.fill();
            }
        }

        // The count: the design's red disc, 19 across over a square of 50, the figure at 12.
        Rectangle {
            readonly property int count: item.badge.count ?? 0

            anchors.right: parent.right
            anchors.top: parent.top
            visible: item.badge.countVisible === true && count > 0
            height: Math.round(box.width * 19 / 50)
            width: Math.max(height, Math.round(figure.implicitWidth + height * 0.55))
            radius: height / 2
            color: Qt.rgba(227 / 255, 39 / 255, 48 / 255, 1)

            Text {
                id: figure
                anchors.centerIn: parent
                text: parent.count > 9999 ? "9,999+" : parent.count.toLocaleString(Qt.locale(), "f", 0)
                color: "white"
                font.pixelSize: Math.max(6, Math.round(parent.height * 12 / 19))
            }
        }

        // A starting app's icon is thrown up half its height and falls back, again and
        // again, about two thirds of a second each time.
        SequentialAnimation {
            running: !Kit.Motion.reduced && item.bouncing
            loops: Animation.Infinite
            alwaysRunToEnd: true
            NumberAnimation { target: box; property: "hop"; to: item.dock.tile * 0.5; duration: Kit.Motion.launchHop; easing.type: Kit.Motion.outQuad }
            NumberAnimation { target: box; property: "hop"; to: 0; duration: Kit.Motion.launchHop; easing.type: Kit.Motion.inQuad }
        }
    }

    // The dot under an app that is running: it keeps its size and its place on the plate.
    Rectangle {
        readonly property real across: item.dock.dotOffset

        visible: item.running && item.dock.showsDots
        width: item.dock.dotSize
        height: width
        radius: width / 2
        color: item.dock.dark ? Qt.rgba(1, 1, 1, 0.86) : Qt.rgba(0, 0, 0, 0.86)
        x: item.dock.edge === "left" ? across : item.dock.edge === "right" ? item.width - across - width : (item.width - width) / 2
        y: item.dock.vertical ? (item.height - height) / 2 : item.height - across - height
    }
}
