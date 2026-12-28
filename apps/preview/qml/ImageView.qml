pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSPreview

// A picture: under the toolbar edge to edge, the window opened at its size; at its own
// size if that fits and otherwise as big as fits, until it is zoomed; in the middle of
// Preview's grey where the window is another shape. Over it its markup, and Instant
// Alpha's choice, tinted.
Flickable {
    id: view
    Accessible.role: Accessible.Graphic
    Accessible.name: navigation.fileName

    required property PreviewNavigation navigation
    required property MarkupController markup
    // The picture's editor: what is shown (the file, or the picture as edited) and its size.
    required property PictureEditor editor

    readonly property real zoom: navigation.zoom
    readonly property int turn: navigation.turnOf(0)
    readonly property bool sideways: turn % 180 !== 0
    readonly property size natural: editor.size.width > 0 ? editor.size : Qt.size(picture.implicitWidth, picture.implicitHeight)
    readonly property real shownWidth: (sideways ? natural.height : natural.width) * zoom
    readonly property real shownHeight: (sideways ? natural.width : natural.height) * zoom
    readonly property bool failed: picture.status === Image.Error

    // The zoom at which the picture fits the room, but never bigger than its own size.
    function fitZoom() {
        if (natural.width <= 0)
            return 1;
        const w = sideways ? natural.height : natural.width;
        const h = sideways ? natural.width : natural.height;
        return Math.min(1, width / w, (height - navigation.topRoom) / h);
    }
    // The middle of what is shown of the picture, in its pixels.
    function visibleCentre() {
        const p = frame.mapFromItem(view, width / 2, navigation.topRoom + (height - navigation.topRoom) / 2);
        return Qt.point(Math.max(0, Math.min(natural.width, p.x / zoom)), Math.max(0, Math.min(natural.height, p.y / zoom)));
    }

    contentWidth: Math.max(width, shownWidth)
    contentHeight: Math.max(height, shownHeight + navigation.topRoom)
    boundsBehavior: Flickable.StopAtBounds
    clip: false
    focus: true
    T.ScrollBar.vertical: ScrollBar { topPadding: view.navigation.topRoom }
    T.ScrollBar.horizontal: ScrollBar {}

    Item {
        x: (view.contentWidth - view.shownWidth) / 2
        y: view.navigation.topRoom + (view.contentHeight - view.navigation.topRoom - view.shownHeight) / 2
        width: view.shownWidth
        height: view.shownHeight

        Item {
            id: frame
            anchors.centerIn: parent
            width: view.natural.width * view.zoom
            height: view.natural.height * view.zoom
            rotation: view.turn

            Image {
                id: picture
                anchors.fill: parent
                source: view.editor.imageUrl
                // The file is read in the background; an edit, already in memory, at once.
                asynchronous: source.toString().startsWith("file:")
                autoTransform: true
                smooth: view.zoom < 2
                mipmap: view.zoom < 1
                cache: false
                onStatusChanged: if (status === Image.Ready) Qt.callLater(view.navigation.pictureReady)
            }
            // Instant Alpha's choice.
            Image {
                anchors.fill: parent
                visible: view.editor.hasMask
                source: view.editor.maskUrl
                cache: false
                smooth: true
            }
            MarkupLayer {
                anchors.fill: parent
                host: view.markup
                page: 0
                zoom: view.zoom
                forPdf: false
                editor: view.editor
            }
        }
    }

    Text {
        visible: view.failed
        anchors.centerIn: parent
        text: "The file couldn’t be opened."
        font.pixelSize: WindowMetrics.body
        color: Tokens.colors.labelsSecondary
    }

    WheelHandler {
        acceptedModifiers: Qt.ControlModifier
        onWheel: (event) => {
            if (event.angleDelta.y > 0)
                view.navigation.zoomIn();
            else if (event.angleDelta.y < 0)
                view.navigation.zoomOut();
        }
    }
    PinchHandler {
        target: null
        property real start: 1
        onActiveChanged: if (active) start = view.zoom
        onActiveScaleChanged: if (active) view.navigation.setZoom(start * activeScale)
    }
    Keys.onRightPressed: navigation.nextImage()
    Keys.onLeftPressed: navigation.previousImage()
}
