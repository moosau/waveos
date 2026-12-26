import QtQuick
import WaveOS.Design

// Crop's frame over the whole picture: what is cut away dimmed, the part kept inside a
// white frame with heavy corners, the thirds drawn while it moves. Its corners and sides
// size it (to the ratio chosen, if one is), and inside it drags it along.
Item {
    id: frame

    // The crop, of the picture, from 0 to 1.
    property rect crop: Qt.rect(0, 0, 1, 1)
    // The ratio kept (width over height, in pixels), or 0 for any.
    property real ratio: 0
    // The picture's own width over its height.
    property real pictureAspect: 1
    property bool dragging: false

    signal committed(rect crop)

    readonly property real minimum: 0.04
    readonly property rect shown: Qt.rect(crop.x * width, crop.y * height, crop.width * width, crop.height * height)

    // The ratio in the frame's own units (0 to 1 on each side).
    readonly property real unitRatio: ratio > 0 ? ratio / pictureAspect : 0

    function fit(r) {
        let x = r.x, y = r.y, w = Math.max(minimum, r.width), h = Math.max(minimum, r.height);
        w = Math.min(w, 1);
        h = Math.min(h, 1);
        x = Math.max(0, Math.min(1 - w, x));
        y = Math.max(0, Math.min(1 - h, y));
        return Qt.rect(x, y, w, h);
    }
    // The largest crop of the ratio, centred on the one there is.
    function applyRatio() {
        if (unitRatio <= 0)
            return;
        const cx = crop.x + crop.width / 2, cy = crop.y + crop.height / 2;
        let w = crop.width, h = w / unitRatio;
        if (h > crop.height) {
            h = crop.height;
            w = h * unitRatio;
        }
        if (w > 1) { w = 1; h = w / unitRatio; }
        if (h > 1) { h = 1; w = h * unitRatio; }
        crop = fit(Qt.rect(cx - w / 2, cy - h / 2, w, h));
        committed(crop);
    }

    // The dimmed parts round it.
    Rectangle { x: 0; y: 0; width: parent.width; height: frame.shown.y; color: "#99000000" }
    Rectangle { x: 0; y: frame.shown.y + frame.shown.height; width: parent.width; height: parent.height - y; color: "#99000000" }
    Rectangle { x: 0; y: frame.shown.y; width: frame.shown.x; height: frame.shown.height; color: "#99000000" }
    Rectangle { x: frame.shown.x + frame.shown.width; y: frame.shown.y; width: parent.width - x; height: frame.shown.height; color: "#99000000" }

    Item {
        id: box
        x: frame.shown.x
        y: frame.shown.y
        width: frame.shown.width
        height: frame.shown.height

        Rectangle {
            anchors.fill: parent
            color: "transparent"
            border.width: 1
            border.color: "white"
        }
        // The thirds.
        Repeater {
            model: frame.dragging ? 2 : 0
            Rectangle {
                required property int index
                x: box.width * (index + 1) / 3
                width: 1
                height: box.height
                color: Qt.rgba(1, 1, 1, 0.6)
            }
        }
        Repeater {
            model: frame.dragging ? 2 : 0
            Rectangle {
                required property int index
                y: box.height * (index + 1) / 3
                width: box.width
                height: 1
                color: Qt.rgba(1, 1, 1, 0.6)
            }
        }
        // The heavy corners.
        Repeater {
            model: 4
            Item {
                required property int index
                readonly property bool atRight: index % 2 === 1
                readonly property bool atBottom: index >= 2
                x: atRight ? box.width - 20 : -3
                y: atBottom ? box.height - 20 : -3
                width: 23
                height: 23
                Rectangle { y: parent.atBottom ? 20 : 0; width: 23; height: 3; color: "white" }
                Rectangle { x: parent.atRight ? 20 : 0; width: 3; height: 23; color: "white" }
            }
        }

        // Dragging inside moves it.
        MouseArea {
            anchors.fill: parent
            anchors.margins: 14
            cursorShape: Qt.SizeAllCursor
            property point start
            property rect from
            onPressed: (e) => { start = mapToItem(frame, e.x, e.y); from = frame.crop; frame.dragging = true; }
            onPositionChanged: (e) => {
                const p = mapToItem(frame, e.x, e.y);
                frame.crop = frame.fit(Qt.rect(from.x + (p.x - start.x) / frame.width, from.y + (p.y - start.y) / frame.height, from.width, from.height));
            }
            onReleased: { frame.dragging = false; frame.committed(frame.crop); }
        }
    }

    // The corners and the sides size it: each says which edges it moves.
    Repeater {
        model: [
            { l: 1, t: 1, r: 0, b: 0, cursor: Qt.SizeFDiagCursor }, { l: 0, t: 1, r: 1, b: 0, cursor: Qt.SizeBDiagCursor },
            { l: 1, t: 0, r: 0, b: 1, cursor: Qt.SizeBDiagCursor }, { l: 0, t: 0, r: 1, b: 1, cursor: Qt.SizeFDiagCursor },
            { l: 1, t: 0, r: 0, b: 0, cursor: Qt.SizeHorCursor }, { l: 0, t: 0, r: 1, b: 0, cursor: Qt.SizeHorCursor },
            { l: 0, t: 1, r: 0, b: 0, cursor: Qt.SizeVerCursor }, { l: 0, t: 0, r: 0, b: 1, cursor: Qt.SizeVerCursor }
        ]
        MouseArea {
            required property var modelData
            readonly property bool corner: (modelData.l || modelData.r) && (modelData.t || modelData.b)
            readonly property real grip: 28
            x: modelData.l ? frame.shown.x - grip / 2 : modelData.r ? frame.shown.x + frame.shown.width - grip / 2 : frame.shown.x + grip / 2
            y: modelData.t ? frame.shown.y - grip / 2 : modelData.b ? frame.shown.y + frame.shown.height - grip / 2 : frame.shown.y + grip / 2
            width: modelData.l || modelData.r ? grip : Math.max(0, frame.shown.width - grip)
            height: modelData.t || modelData.b ? grip : Math.max(0, frame.shown.height - grip)
            cursorShape: modelData.cursor
            property point start
            property rect from
            onPressed: (e) => { start = mapToItem(frame, e.x, e.y); from = frame.crop; frame.dragging = true; }
            onPositionChanged: (e) => {
                const p = mapToItem(frame, e.x, e.y);
                const dx = (p.x - start.x) / frame.width, dy = (p.y - start.y) / frame.height;
                let x0 = from.x, y0 = from.y, x1 = from.x + from.width, y1 = from.y + from.height;
                if (modelData.l) x0 = Math.max(0, Math.min(x1 - frame.minimum, x0 + dx));
                if (modelData.r) x1 = Math.min(1, Math.max(x0 + frame.minimum, x1 + dx));
                if (modelData.t) y0 = Math.max(0, Math.min(y1 - frame.minimum, y0 + dy));
                if (modelData.b) y1 = Math.min(1, Math.max(y0 + frame.minimum, y1 + dy));
                let w = x1 - x0, h = y1 - y0;
                if (frame.unitRatio > 0) {
                    // Kept to the ratio: the side dragged leads, the other follows.
                    if ((modelData.l || modelData.r) && !(modelData.t || modelData.b) || (corner && Math.abs(dx) > Math.abs(dy)))
                        h = w / frame.unitRatio;
                    else
                        w = h * frame.unitRatio;
                    if (modelData.l) x0 = x1 - w;
                    if (modelData.t) y0 = y1 - h;
                    if (!modelData.t && !modelData.b) y0 = from.y + (from.height - h) / 2;
                    if (!modelData.l && !modelData.r) x0 = from.x + (from.width - w) / 2;
                    if (x0 < 0 || y0 < 0 || x0 + w > 1 || y0 + h > 1)
                        return;
                }
                frame.crop = frame.fit(Qt.rect(x0, y0, w, h));
            }
            onReleased: { frame.dragging = false; frame.committed(frame.crop); }
        }
    }
}
