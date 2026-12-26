import QtQuick
import QtQuick.Effects
import org.kde.layershell as LayerShell
import WaveOS.Design as D
import WaveOSShell

// The floating thumbnail, as the design shows one after a screenshot or a recording when
// Show Floating Thumbnail is on: a small picture of it slides in at the bottom right of the
// screen and stays about five seconds (while the pointer is not on it), then slides back
// out and the file is saved where the bar says.
//
// Clicked, it opens in Preview, for markup (a film in the film player). Swiped or dragged
// to the right it goes at once and is saved. Dragged anywhere else it is the file: dropped
// into an app, a Files window or onto the desktop, it is put there instead of being saved.
// Its menu (right click) saves it to the Desktop, Documents or the clipboard instead,
// opens it, shows it in Files, deletes it, or closes it (and saves it).
//
// The file waits meanwhile in the cache (Screenshot.cpp), which is what the drag hands out.
Window {
    id: window

    // The picture's room: its longer side at most this, in proportion.
    readonly property int most: 180
    // From the screen's right and bottom edges.
    readonly property int edge: 20
    // Room round it for its shadow.
    readonly property int room: 30
    readonly property int radius: 8
    // How long it stays, and how long it takes to come and go (from the motion tokens).
    readonly property int stay: 5000
    readonly property int arriveTime: D.Motion.spatial
    readonly property int leaveTime: D.Motion.control
    // How far a swipe to the right must go to send it away.
    readonly property int swipeFar: 36

    // What it shows: the shot it arrived with (screenshot.shot).
    property var shot: ({})
    readonly property real shotWidth: shot.width ?? 1
    readonly property real shotHeight: shot.height ?? 1
    readonly property real scale: Math.min(most / Math.max(1, shotWidth), most / Math.max(1, shotHeight))
    readonly property int cardWidth: Math.max(24, Math.round(shotWidth * scale))
    readonly property int cardHeight: Math.max(24, Math.round(shotHeight * scale))

    // How far to the right of its place the card is: off the screen before it comes, 0
    // where it rests.
    property real offset: travel
    readonly property real travel: cardWidth + edge + room
    property bool leaving: false
    // The file is being dragged elsewhere.
    property bool carrying: false

    width: cardWidth + edge + 2 * room
    height: cardHeight + edge + 2 * room
    visible: false
    color: "transparent"
    title: "Screenshot Thumbnail"

    LayerShell.Window.scope: "screenshot-thumbnail"
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.anchors: LayerShell.Window.AnchorBottom | LayerShell.Window.AnchorRight
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone

    Connections {
        target: screenshot
        function onShotChanged() {
            if (screenshot.shot.file !== undefined) {
                window.arrive(screenshot.shot);
            } else if (!window.leaving) {
                // Done with in some other way (its menu, a click, a new shot): gone at once.
                window.hide();
            }
        }
    }

    function arrive(shot) {
        slide.stop();
        leaving = false;
        carrying = false;
        window.shot = shot;
        offset = travel;
        visible = true;
        dragImage.Drag.imageSource = "";
        slide.from = travel;
        slide.to = 0;
        slide.duration = arriveTime;
        slide.easing.type = D.Motion.outCubic;
        slide.then = null;
        slide.start();
        wait.restart();
    }
    // Slides out to the right, then does `then`.
    function go(then) {
        if (leaving) {
            return;
        }
        leaving = true;
        wait.stop();
        slide.stop();
        slide.from = offset;
        slide.to = travel;
        slide.duration = D.Motion.reduced ? 0 : Math.max(100, leaveTime * (travel - offset) / travel);
        slide.easing.type = D.Motion.outCubic;
        slide.then = then;
        slide.start();
    }
    function hide() {
        slide.stop();
        wait.stop();
        menu.close();
        visible = false;
        leaving = false;
        carrying = false;
    }

    NumberAnimation {
        id: slide
        property var then: null
        target: window
        property: "offset"
        onFinished: {
            // In place and drawn: its picture is taken now for a drag to show.
            if (!window.leaving && window.offset === 0 && dragImage.Drag.imageSource == "") {
                dragImage.grab();
            }
            if (window.leaving) {
                const then = slide.then;
                slide.then = null;
                window.hide();
                if (then) {
                    then();
                }
            }
        }
    }

    // Its five seconds, which stand still while the pointer is on it or its menu is open.
    Timer {
        id: wait
        interval: window.stay
        onTriggered: {
            if (hover.hovered || menu.visible || window.carrying || drag.active) {
                wait.restart();
            } else {
                window.go(() => screenshot.keepShot());
            }
        }
    }

    Item {
        id: card
        x: window.room + window.offset
        y: window.room
        width: window.cardWidth
        height: window.cardHeight
        opacity: window.carrying ? 0.4 : 1

        RectangularShadow {
            anchors.fill: parent
            radius: window.radius
            blur: 22
            offset.y: 4
            color: Qt.rgba(0, 0, 0, Look.dark ? 0.55 : 0.32)
        }
        // Where it takes clicks: the card alone, the rest of the window lets them through.
        D.GlassBackdrop {
            anchors.fill: parent
            radius: window.radius
            maskInput: true
        }
        Image {
            id: picture
            anchors.fill: parent
            source: window.shot.picture ?? ""
            sourceSize: Qt.size(2 * window.cardWidth, 2 * window.cardHeight)
            fillMode: Image.PreserveAspectCrop
            cache: false
            asynchronous: false
            layer.enabled: true
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: corners
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1.0
            }
        }
        Item {
            id: corners
            visible: false
            layer.enabled: true
            width: card.width
            height: card.height

            D.SquircleRect {
                anchors.fill: parent
                radius: window.radius
                color: "black"
            }
        }
        // Its edge: a hairline, so a white picture shows on a white desktop.
        D.SquircleRect {
            anchors.fill: parent
            radius: window.radius
            color: "transparent"
            border.width: 1
            border.color: Look.dark ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(0, 0, 0, 0.16)
        }
        // A film's sign: a play triangle on a dark disc.
        Rectangle {
            visible: window.shot.video === true
            anchors.centerIn: parent
            width: 34
            height: 34
            radius: 17
            color: Qt.rgba(0, 0, 0, 0.5)

            Canvas {
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: 2
                width: 14
                height: 16
                onPaint: {
                    const c = getContext("2d");
                    c.reset();
                    c.fillStyle = "white";
                    c.beginPath();
                    c.moveTo(0, 0);
                    c.lineTo(14, 8);
                    c.lineTo(0, 16);
                    c.closePath();
                    c.fill();
                }
            }
        }

        // What a drag hands out: the file, with a small picture of it under the pointer.
        Item {
            id: dragImage
            anchors.fill: parent
            Drag.dragType: Drag.Automatic
            Drag.supportedActions: Qt.CopyAction
            Drag.mimeData: window.shot.url !== undefined ? {"text/uri-list": window.shot.url + "\r\n"} : {}
            Drag.hotSpot.x: width / 2
            Drag.hotSpot.y: height / 2
            Drag.onDragFinished: dropAction => {
                window.carrying = false;
                Drag.active = false;
                if (dropAction !== Qt.IgnoreAction) {
                    // Put where it was dropped instead of being saved.
                    window.hide();
                    screenshot.shotDropped();
                } else {
                    wait.restart();
                }
            }

            function grab() {
                if (picture.status !== Image.Ready || picture.width < 1 || picture.height < 1) {
                    return;
                }
                picture.grabToImage(result => {
                    dragImage.Drag.imageSource = result.url;
                });
            }
        }

        HoverHandler {
            id: hover
        }
        TapHandler {
            acceptedButtons: Qt.LeftButton
            onTapped: {
                if (!window.leaving) {
                    window.hide();
                    screenshot.openShot();
                }
            }
        }
        TapHandler {
            acceptedButtons: Qt.RightButton
            onTapped: menu.popup()
        }
        // A drag: to the right it is a swipe, which sends it away; any other way it is
        // the file.
        DragHandler {
            id: drag
            target: null
            property string kind: ""
            onActiveChanged: {
                if (active) {
                    kind = "";
                    return;
                }
                if (kind === "swipe") {
                    if (window.offset >= window.swipeFar) {
                        window.go(() => screenshot.keepShot());
                    } else {
                        slide.stop();
                        slide.from = window.offset;
                        slide.to = 0;
                        slide.duration = D.Motion.control;
                        slide.easing.type = D.Motion.outCubic;
                        slide.then = null;
                        slide.start();
                    }
                }
                kind = "";
            }
            onActiveTranslationChanged: {
                if (window.leaving) {
                    return;
                }
                if (kind === "") {
                    const t = activeTranslation;
                    if (t.x > 0 && t.x > 2 * Math.abs(t.y)) {
                        kind = "swipe";
                    } else {
                        kind = "file";
                        window.carrying = true;
                        dragImage.Drag.active = true;
                    }
                }
                if (kind === "swipe") {
                    window.offset = Math.max(0, activeTranslation.x);
                }
            }
        }
    }

    DropMenu {
        id: menu
        readonly property bool video: window.shot.video === true

        DropMenuItem {
            text: "Save to Desktop"
            onTriggered: { window.hide(); screenshot.moveShot("desktop"); }
        }
        DropMenuItem {
            text: "Save to Documents"
            onTriggered: { window.hide(); screenshot.moveShot("documents"); }
        }
        DropMenuItem {
            text: "Save to Clipboard"
            enabled: !menu.video
            onTriggered: { window.hide(); screenshot.moveShot("clipboard"); }
        }
        DropMenuSeparator {}
        DropMenuItem {
            text: menu.video ? "Open in Video Player" : "Open in Preview"
            onTriggered: { window.hide(); screenshot.openShot(); }
        }
        DropMenuSeparator {}
        DropMenuItem {
            text: "Show in Files"
            onTriggered: { window.hide(); screenshot.revealShot(); }
        }
        DropMenuItem {
            text: "Delete"
            onTriggered: { window.hide(); screenshot.deleteShot(); }
        }
        DropMenuSeparator {}
        DropMenuItem {
            text: "Close"
            onTriggered: window.go(() => screenshot.keepShot())
        }
    }
}
