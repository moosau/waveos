pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSPhotos

// The photos of a collection in a grid, oldest first, as Photos' All Photos: zoomed in,
// each picture whole in its square cell with room round it (the aspect ratio grid, as 512
// Pixels has it at five a row); zoomed out, cropped square with hairline gaps.
// A click selects (⌃ adds, ⇧ extends), a drag across empty room selects what it crosses, a
// drag from a selected picture carries the selection (onto an album), and a double click
// opens it. Thumbnails come from ThumbnailProvider, which keeps them on disk.
GridView {
    id: grid

    required property PhotoModel photos
    property int columns: 5
    property real topInset: Look.gridTop
    readonly property bool square: columns >= Look.squareFrom
    readonly property real gap: square ? Look.squareGap : cellWidth * Look.gridGapRatio
    // What the pictures of a row and the gaps between them have. A cell has half a gap on
    // each side of its picture, so the margins are that much less than the pictures' own.
    readonly property real picturesWidth: width - Look.gridLeft - Look.gridRight
    // The first and last rows on screen, for the toolbar's subtitle.
    readonly property int firstVisible: Math.max(0, indexAt(cellWidth / 2, contentY + topInset + 2))
    readonly property int lastVisible: {
        const i = indexAt((columns - 0.5) * cellWidth, contentY + height - 4);
        return i >= 0 ? i : count - 1;
    }

    signal opened(int row)
    signal menuRequested(int row)

    model: photos
    clip: false
    leftMargin: Look.gridLeft - gap / 2
    rightMargin: Look.gridRight - gap / 2
    topMargin: topInset
    bottomMargin: 16
    cellWidth: Math.floor((square ? (picturesWidth + Look.squareGap) / columns
                                  : picturesWidth / (columns - Look.gridGapRatio)) * 100) / 100
    cellHeight: cellWidth
    cacheBuffer: Math.max(0, cellHeight * 3)
    reuseItems: true
    boundsBehavior: Flickable.StopAtBounds
    pixelAligned: true
    flickDeceleration: 4000
    maximumFlickVelocity: 6000
    T.ScrollBar.vertical: ScrollBar {}

    // When photos come or go, the grid stays at the photo it showed first, or at the end if
    // it was there.
    Connections {
        id: keeper
        target: grid.photos
        property string keep
        property bool atEnd: false
        function onModelAboutToBeReset() {
            keeper.keep = grid.photos.pathAt(grid.firstVisible);
            keeper.atEnd = grid.atYEnd;
        }
        function onModelReset() {
            const atEnd = keeper.atEnd, keep = keeper.keep;
            Qt.callLater(() => {
                if (atEnd)
                    grid.positionViewAtEnd();
                else if (keep !== "" && grid.photos.rowOf(keep) >= 0)
                    grid.positionViewAtIndex(grid.photos.rowOf(keep), GridView.Beginning);
            });
        }
    }

    function scrollToRow(row, where) {
        if (row >= 0 && row < count)
            positionViewAtIndex(row, where === undefined ? GridView.Contain : where);
    }

    delegate: Item {
        id: cell

        required property int index
        required property string thumb
        required property real aspect
        required property bool favourite
        required property bool video
        required property real duration
        required property bool selected

        readonly property real box: grid.cellWidth - grid.gap
        readonly property real picWidth: grid.square ? box : (aspect >= 1 ? box : box * aspect)
        readonly property real picHeight: grid.square ? box : (aspect >= 1 ? box / aspect : box)

        width: grid.cellWidth
        height: grid.cellHeight

        Rectangle {
            id: frame
            x: (cell.width - cell.picWidth) / 2
            y: (cell.height - cell.picHeight) / 2
            width: cell.picWidth
            height: cell.picHeight
            color: pic.status === Image.Ready ? "transparent" : Tokens.colors.fillsOpaqueQuaternary

            Image {
                id: pic
                anchors.fill: parent
                source: cell.thumb
                asynchronous: true
                fillMode: grid.square ? Image.PreserveAspectCrop : Image.Stretch
                sourceSize: Qt.size(Math.ceil(cell.box * Screen.devicePixelRatio), Math.ceil(cell.box * Screen.devicePixelRatio))
                smooth: true
                mipmap: grid.columns >= 9
                opacity: status === Image.Ready ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Motion.instant } }
            }

            // A video's length, at its foot, on a shade that keeps it legible.
            Rectangle {
                visible: cell.video
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: Math.min(28, parent.height / 2)
                gradient: Gradient {
                    GradientStop { position: 0; color: "#00000000" }
                    GradientStop { position: 1; color: "#66000000" }
                }
            }
            Text {
                visible: cell.video && cell.box > 50
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 5
                text: Look.duration(cell.duration)
                color: "white"
                font.pixelSize: WindowMetrics.caption
                font.weight: Font.DemiBold
            }
            // A favourite: a white heart at its bottom-left corner.
            SymbolIcon {
                visible: cell.favourite && cell.box > 40
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                anchors.margins: 5
                size: 13
                source: Look.sym("photos-heart-fill")
                color: "white"
            }

            // The picture's corners, rounded: a ring in the window's colour whose inside is the
            // picture's shape (a mask on each picture would cost a texture apiece).
            Rectangle {
                visible: !grid.square
                anchors.fill: parent
                anchors.margins: -border.width
                color: "transparent"
                radius: Look.gridCorner + border.width
                border.width: 3
                border.color: Tokens.colors.windowBackground
            }

            // Selected: a ring of the accent round the picture, and a tick at its corner.
            Rectangle {
                visible: cell.selected
                anchors.fill: parent
                anchors.margins: -3
                color: "transparent"
                radius: grid.square ? 3 : Look.gridCorner + 3
                border.width: 3
                border.color: Tokens.colors.accent
            }
            Rectangle {
                visible: cell.selected && cell.box > 44
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 5
                width: 18
                height: 18
                radius: 9
                color: Tokens.colors.accent
                border.width: 1.5
                border.color: "white"
                Glyph {
                    anchors.centerIn: parent
                    width: 10
                    height: 10
                    name: "check"
                    color: "white"
                }
            }
        }
    }

    // What a drag from the grid carries: the selection, shown as its first picture with
    // their number, as Photos' drag shows them.
    Item {
        id: carried
        parent: grid
        property var paths: []
        property string firstThumb
        width: 64
        height: 64
        visible: Drag.active
        Drag.keys: ["photos"]
        Drag.hotSpot.x: 32
        Drag.hotSpot.y: 32

        Rectangle {
            anchors.fill: parent
            radius: 8
            color: "white"
            border.color: Qt.rgba(0, 0, 0, 0.2)
            Image {
                anchors.fill: parent
                anchors.margins: 3
                source: carried.firstThumb
                fillMode: Image.PreserveAspectCrop
                sourceSize: Qt.size(128, 128)
            }
        }
        Rectangle {
            visible: carried.paths.length > 1
            x: parent.width - width / 2 - 4
            y: -height / 2 + 4
            width: Math.max(22, countLabel.implicitWidth + 10)
            height: 22
            radius: 11
            color: Look.badgeRed
            Text {
                id: countLabel
                anchors.centerIn: parent
                text: carried.paths.length
                color: "white"
                font.pixelSize: Tokens.calloutRegular.pixelSize
                font.weight: Font.Bold
            }
        }
    }

    // The band a drag across empty room draws.
    Rectangle {
        id: band
        parent: grid
        visible: false
        color: Qt.rgba(Tokens.colors.accent.r, Tokens.colors.accent.g, Tokens.colors.accent.b, 0.15)
        border.width: 1
        border.color: Tokens.colors.accent
    }

    MouseArea {
        id: mouse
        parent: grid
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        preventStealing: true

        property int pressedRow: -1
        property point start
        property bool moved: false
        property bool banding: false
        property var before: []
        property real startContentY: 0

        function rowAt(x, y) {
            return grid.indexAt(x + grid.contentX, y + grid.contentY);
        }
        // The rows a band from `a` to `b` (in the grid's content) crosses.
        function rowsIn(ax, ay, bx, by) {
            const rows = [];
            const x0 = Math.min(ax, bx) - grid.leftMargin, x1 = Math.max(ax, bx) - grid.leftMargin;
            const y0 = Math.min(ay, by), y1 = Math.max(ay, by);
            const c0 = Math.max(0, Math.floor(x0 / grid.cellWidth)), c1 = Math.min(grid.columns - 1, Math.floor(x1 / grid.cellWidth));
            const r0 = Math.max(0, Math.floor(y0 / grid.cellHeight)), r1 = Math.floor(y1 / grid.cellHeight);
            for (let r = r0; r <= r1; ++r)
                for (let c = c0; c <= c1; ++c) {
                    const i = r * grid.columns + c;
                    if (i < grid.count)
                        rows.push(i);
                }
            return rows;
        }

        onWheel: (wheel) => {
            if (wheel.modifiers & Qt.ControlModifier) {
                grid.zoomBy(wheel.angleDelta.y > 0 ? -1 : 1);
                wheel.accepted = true;
            } else {
                wheel.accepted = false;
            }
        }
        onPressed: (event) => {
            grid.forceActiveFocus();
            const row = rowAt(event.x, event.y);
            start = Qt.point(event.x, event.y);
            startContentY = grid.contentY;
            moved = false;
            banding = false;
            pressedRow = row;
            if (event.button === Qt.RightButton) {
                if (row >= 0 && !grid.photos.isSelected(row))
                    grid.photos.select(row, 0);
                grid.menuRequested(row);
                pressedRow = -1;
                return;
            }
            if (row >= 0) {
                // A selected one stays selected with the others until the release, so the
                // whole selection can be dragged.
                if (!grid.photos.isSelected(row) || (event.modifiers & (Qt.ControlModifier | Qt.ShiftModifier)))
                    grid.photos.select(row, event.modifiers);
            } else {
                before = (event.modifiers & (Qt.ControlModifier | Qt.ShiftModifier)) ? grid.photos.selectedPaths() : [];
                if (before.length === 0)
                    grid.photos.clearSelection();
                banding = true;
            }
        }
        onPositionChanged: (event) => {
            if (!pressed)
                return;
            const dx = event.x - start.x, dy = event.y - start.y;
            if (!moved && Math.abs(dx) + Math.abs(dy) < 6)
                return;
            moved = true;
            if (banding) {
                const ay = start.y + startContentY, by = event.y + grid.contentY;
                band.x = Math.min(start.x, event.x);
                band.y = Math.min(ay, by) - grid.contentY;
                band.width = Math.abs(dx);
                band.height = Math.abs(by - ay);
                band.visible = true;
                grid.photos.setSelection(rowsIn(start.x + grid.contentX, ay, event.x + grid.contentX, by), before);
                // Near the top or the foot, the grid scrolls on.
                if (event.y > grid.height - 30)
                    grid.contentY = Math.min(grid.contentHeight - grid.height + grid.bottomMargin, grid.contentY + 12);
                else if (event.y < grid.topInset)
                    grid.contentY = Math.max(-grid.topMargin, grid.contentY - 12);
            } else if (pressedRow >= 0) {
                if (!carried.Drag.active) {
                    carried.paths = grid.photos.selectedPaths();
                    carried.firstThumb = grid.photos.get(pressedRow).thumb;
                    carried.Drag.active = true;
                }
                carried.x = event.x - 32;
                carried.y = event.y - 32;
            }
        }
        onReleased: (event) => {
            if (carried.Drag.active) {
                carried.Drag.drop();
                carried.Drag.active = false;
            } else if (!moved && pressedRow >= 0 && !(event.modifiers & (Qt.ControlModifier | Qt.ShiftModifier)))
                grid.photos.select(pressedRow, 0);
            band.visible = false;
            banding = false;
            pressedRow = -1;
        }
        onDoubleClicked: (event) => {
            const row = rowAt(event.x, event.y);
            if (row >= 0)
                grid.opened(row);
        }
    }

    signal zoomRequested(int step)
    function zoomBy(step) {
        zoomRequested(step);
    }
}
