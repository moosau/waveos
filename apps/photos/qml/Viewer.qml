pragma ComponentBehavior: Bound
import QtQuick
import QtMultimedia
import WaveOS.Design
import WaveOSPhotos

// One photo or video, filling the window under the toolbar, as Photos opens it from the
// grid: zoomed with ⌃+ and ⌃−, a pinch, ⌃ and the wheel, or a double click (to the
// picture's own pixels and back); the arrows at its sides, the arrow keys or a swipe go to
// the one before or after. It is drawn from its file at the size shown, read whole once
// zoomed in, and with its edits drawn (Render) when it has some. A video plays here, with
// its controls on glass at its foot.
Item {
    id: viewer

    required property PhotoModel photos
    property int row: -1
    property real topInset: Look.toolbarHeight
    // Room kept at the right for Info.
    property real rightInset: 0
    property real zoom: 1
    readonly property var info: {
        library.revision;
        return row >= 0 ? photos.get(row) : ({});
    }
    readonly property bool isVideo: info.video === true
    readonly property real aspect: info.aspect || 1
    readonly property real areaWidth: width - rightInset
    readonly property real areaHeight: height - topInset
    readonly property real fitWidth: Math.min(areaWidth, areaHeight * aspect)
    readonly property real fitHeight: fitWidth / aspect
    // How far it zooms: to twice the picture's own pixels.
    readonly property real maxZoom: Math.max(2, 2 * (info.width || 1) / Math.max(1, fitWidth))
    readonly property bool zoomed: zoom > 1.01

    signal step(int delta)

    function zoomTo(z, cx, cy) {
        const old = zoom;
        const next = Math.max(1, Math.min(maxZoom, z));
        if (next === old)
            return;
        // Keep the point under the pointer (or the middle) where it is.
        const px = cx === undefined ? flick.width / 2 : cx, py = cy === undefined ? flick.height / 2 : cy;
        const fx = (flick.contentX + px) / flick.contentWidth, fy = (flick.contentY + py) / flick.contentHeight;
        zoom = next;
        flick.contentX = Math.max(0, fx * flick.contentWidth - px);
        flick.contentY = Math.max(0, fy * flick.contentHeight - py);
        flick.returnToBounds();
    }
    function zoomIn() { zoomTo(zoom * 1.5); }
    function zoomOut() { zoomTo(zoom / 1.5); }
    function actualSize() {
        zoomTo(zoom > 1.01 ? 1 : (info.width || fitWidth) / fitWidth);
    }
    onRowChanged: zoom = 1

    Rectangle {
        anchors.fill: parent
        color: Tokens.colors.windowBackground
    }

    Flickable {
        id: flick
        x: 0
        y: viewer.topInset
        width: viewer.areaWidth
        height: viewer.areaHeight
        visible: !viewer.isVideo
        clip: true
        contentWidth: Math.max(width, viewer.fitWidth * viewer.zoom)
        contentHeight: Math.max(height, viewer.fitHeight * viewer.zoom)
        interactive: viewer.zoomed
        boundsBehavior: Flickable.StopAtBounds

        Item {
            id: picture
            x: (flick.contentWidth - width) / 2 + swipe.offset
            y: (flick.contentHeight - height) / 2
            width: viewer.fitWidth * viewer.zoom
            height: viewer.fitHeight * viewer.zoom

            // The thumbnail at once, under the picture while it is read.
            Image {
                anchors.fill: parent
                source: viewer.info.thumb || ""
                sourceSize: Qt.size(768, 768)
                visible: full.status !== Image.Ready
                asynchronous: true
            }
            Image {
                id: full
                anchors.fill: parent
                asynchronous: true
                autoTransform: true
                smooth: true
                mipmap: !viewer.zoomed
                cache: false
                source: viewer.isVideo || !viewer.info.path ? ""
                      : viewer.info.edited ? String(viewer.info.thumb).replace("image://thumb/", "image://render/")
                      : viewer.info.fileUrl
                // Read at the size shown; whole once zoomed in.
                sourceSize: viewer.zoomed ? undefined
                          : Qt.size(Math.ceil(viewer.fitWidth * Screen.devicePixelRatio), Math.ceil(viewer.fitHeight * Screen.devicePixelRatio))
            }
        }

        MouseArea {
            anchors.fill: parent
            parent: flick
            acceptedButtons: Qt.LeftButton
            onDoubleClicked: (event) => viewer.actualSize()
            onWheel: (wheel) => {
                if (wheel.modifiers & Qt.ControlModifier) {
                    viewer.zoomTo(viewer.zoom * (wheel.angleDelta.y > 0 ? 1.15 : 1 / 1.15), wheel.x, wheel.y);
                } else if (!viewer.zoomed && Math.abs(wheel.angleDelta.x) > Math.abs(wheel.angleDelta.y) && Math.abs(wheel.angleDelta.x) >= 120) {
                    viewer.step(wheel.angleDelta.x < 0 ? 1 : -1);
                } else {
                    wheel.accepted = false;
                }
            }
        }
        PinchHandler {
            target: null
            property real startZoom: 1
            onActiveChanged: if (active) startZoom = viewer.zoom
            onActiveScaleChanged: viewer.zoomTo(startZoom * activeScale, centroid.position.x, centroid.position.y)
        }
        // A swipe sideways, not zoomed in, goes to the one before or after.
        DragHandler {
            id: swipe
            target: null
            enabled: !viewer.zoomed
            xAxis.enabled: true
            yAxis.enabled: false
            property real offset: active ? translation.x : 0
            onActiveChanged: if (!active) {
                if (translation.x < -flick.width * 0.12)
                    viewer.step(1);
                else if (translation.x > flick.width * 0.12)
                    viewer.step(-1);
            }
        }
    }

    // A video, played here.
    Loader {
        id: movie
        x: 0
        y: viewer.topInset
        width: viewer.areaWidth
        height: viewer.areaHeight
        active: viewer.isVideo
        sourceComponent: Item {
            id: video
            property alias player: player

            MediaPlayer {
                id: player
                source: viewer.info.fileUrl || ""
                audioOutput: AudioOutput { id: sound }
                videoOutput: output
                Component.onCompleted: play()
            }
            VideoOutput {
                id: output
                anchors.fill: parent
                fillMode: VideoOutput.PreserveAspectFit
            }
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                onClicked: player.playbackState === MediaPlayer.PlayingState ? player.pause() : player.play()
                onPositionChanged: controls.shown = true
            }
            // Its controls: play and pause, where it is, how long it is, and the sound.
            Item {
                id: controls
                property bool shown: true
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 20
                width: Math.min(parent.width - 40, 560)
                height: 44
                opacity: shown || player.playbackState !== MediaPlayer.PlayingState ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Motion.control } }
                Timer {
                    running: controls.shown
                    interval: 2500
                    onTriggered: controls.shown = false
                }
                LiquidWave {
                    anchors.fill: parent
                    size: LiquidWave.Medium
                    radius: height / 2
                }
                SymbolIcon {
                    id: playButton
                    x: 16
                    anchors.verticalCenter: parent.verticalCenter
                    size: 18
                    source: Look.sym(player.playbackState === MediaPlayer.PlayingState ? "pause" : "play")
                    color: Tokens.colors.labelsPrimary
                    ActionArea {
                        label: player.playbackState === MediaPlayer.PlayingState ? qsTr("Pause") : qsTr("Play")
                        anchors.margins: -8
                        onClicked: player.playbackState === MediaPlayer.PlayingState ? player.pause() : player.play()
                    }
                }
                Text {
                    id: elapsed
                    x: 48
                    anchors.verticalCenter: parent.verticalCenter
                    text: Look.duration(player.position)
                    color: Tokens.colors.labelsSecondary
                    font.pixelSize: WindowMetrics.caption
                    font.features: { "tnum": 1 }
                }
                Slider {
                    id: scrubber
                    anchors.left: elapsed.right
                    anchors.leftMargin: 10
                    anchors.right: remaining.left
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    controlSize: Design.Small
                    from: 0
                    to: Math.max(1, player.duration)
                    value: pressed ? value : player.position
                    onMoved: player.position = value
                }
                Text {
                    id: remaining
                    anchors.right: muteButton.left
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    text: "-" + Look.duration(Math.max(0, player.duration - player.position))
                    color: Tokens.colors.labelsSecondary
                    font.pixelSize: WindowMetrics.caption
                    font.features: { "tnum": 1 }
                }
                SymbolIcon {
                    id: muteButton
                    anchors.right: parent.right
                    anchors.rightMargin: 16
                    anchors.verticalCenter: parent.verticalCenter
                    size: 18
                    source: Look.sym(sound.muted ? "volume-muted" : "volume-high")
                    color: Tokens.colors.labelsPrimary
                    ActionArea {
                        label: sound.muted ? qsTr("Unmute") : qsTr("Mute")
                        anchors.margins: -8
                        onClicked: sound.muted = !sound.muted
                    }
                }
            }
        }
    }

    // The arrows to the one before and after, while the pointer is over the photo.
    HoverHandler {
        id: hover
    }
    GlassButton {
        Accessible.name: qsTr("Previous Photo")
        implicitHeight: Look.arrowSize
        x: 16
        y: viewer.topInset + (viewer.areaHeight - height) / 2
        glyph: "chevronLeft"
        visible: hover.hovered && viewer.row > 0 && !viewer.zoomed
        onClicked: viewer.step(-1)
    }
    GlassButton {
        Accessible.name: qsTr("Next Photo")
        implicitHeight: Look.arrowSize
        x: viewer.areaWidth - width - 16
        y: viewer.topInset + (viewer.areaHeight - height) / 2
        glyph: "chevronRight"
        visible: hover.hovered && viewer.row < viewer.photos.count - 1 && !viewer.zoomed
        onClicked: viewer.step(1)
    }
}
