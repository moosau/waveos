pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import WaveOS.Design
import WaveOSPreview
import "markup.js" as Markup

// The markup on one page of a PDF, or on a picture, laid over it at its zoom (its
// coordinates are the page's points, or the picture's pixels, times the zoom), and what the
// pointer does there: with the Text Selection tool it chooses text (and, with the
// highlighter on, highlights it); with Rectangular Selection it chooses a part; with Sketch
// it draws; with Instant Alpha it chooses a colour to take away. A shape, a sketch, a text
// box or a note is chosen by clicking it, moved by dragging it and sized by its handles, as
// in Preview; a text box's words and a note's are edited in place (a double click).
Item {
    id: layer

    required property MarkupController host
    required property int page
    required property real zoom
    // A PDF's page (text can be chosen), or a picture.
    property bool forPdf: true
    // A picture's editor, for Instant Alpha.
    property PictureEditor editor: null
    // Off for a thumbnail: the markup drawn, and nothing more.
    property bool interactive: true

    readonly property var mine: host.annotations.filter(a => a.page === layer.page)
    readonly property var chosen: host.selectedAnnotation && host.selectedAnnotation.page === layer.page ? host.selectedAnnotation : null
    readonly property string tool: host.tool
    // How far the chosen annotation is being dragged (its handles go with it).
    property point dragShift: Qt.point(0, 0)
    // A colour of the text chosen, multiplied into the page: the selection blue, which is
    // the accent mixed 30% into white (179, 215, 255 for the blue).
    readonly property color selectionColour: {
        const c = Tokens.colors.accent;
        return Qt.rgba(1 - 0.3 * (1 - c.r), 1 - 0.3 * (1 - c.g), 1 - 0.3 * (1 - c.b), 1);
    }

    function at(mouse) {
        return Qt.point(mouse.x / zoom, mouse.y / zoom);
    }

    // ---- highlights, and the text chosen ----------------------------------------------

    Repeater {
        model: layer.mine.filter(a => a.kind === "highlight")
        delegate: MultiplyRects {
            required property var modelData
            anchors.fill: parent
            rects: modelData.quads
            color: modelData.color
            zoom: layer.zoom
        }
    }
    MultiplyRects {
        anchors.fill: parent
        visible: layer.interactive && layer.forPdf && layer.host.selPage === layer.page
        rects: visible ? layer.host.selectionQuads : []
        color: layer.selectionColour
        zoom: layer.zoom
    }
    // A highlight chosen (to change its colour or take it away) is outlined.
    Rectangle {
        readonly property rect box: layer.chosen && Markup.isMarkup(layer.chosen.kind) ? Markup.quadBounds(layer.chosen.quads) : Qt.rect(0, 0, 0, 0)
        visible: layer.interactive && box.width > 0
        x: box.x * layer.zoom - 2
        y: box.y * layer.zoom - 2
        width: box.width * layer.zoom + 4
        height: box.height * layer.zoom + 4
        radius: 3
        color: "transparent"
        border.width: 1.5
        border.color: Tokens.colors.accent
    }

    // ---- what the pointer does on the page ---------------------------------------------

    MouseArea {
        id: pointer
        enabled: layer.interactive

        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true
        cursorShape: layer.tool === "sketch" || layer.tool === "area" || layer.tool === "alpha" ? Qt.CrossCursor
                   : layer.forPdf ? Qt.IBeamCursor : Qt.ArrowCursor

        property point start
        property point startScreen
        property bool dragged: false
        property var strokes: []
        property var stroke: []

        onPressed: (mouse) => {
            layer.host.navigation.forceActiveFocusOnPages();
            layer.host.finishEditing();
            start = layer.at(mouse);
            startScreen = Qt.point(mouse.x, mouse.y);
            dragged = false;
            switch (layer.tool) {
            case "sketch":
                stroke = [start];
                strokes = [];
                live.annotation = Markup.inkFrom([stroke], layer.host.styleBase());
                break;
            case "area":
                layer.host.selectedId = "";
                layer.host.area = { page: layer.page, x: start.x, y: start.y, w: 0, h: 0 };
                break;
            case "alpha":
                if (layer.editor)
                    layer.editor.choose(Qt.point(Math.floor(start.x), Math.floor(start.y)), 12);
                break;
            default: {
                layer.host.clearTextSelection();
                layer.host.area = null;
                // A click on a highlight chooses it.
                const hit = layer.mine.slice().reverse().find(a => Markup.isMarkup(a.kind) && Markup.hitsQuads(a.quads, start.x, start.y));
                layer.host.selectedId = hit ? hit.id : "";
            }
            }
        }
        onPositionChanged: (mouse) => {
            if (!pressed)
                return;
            const p = layer.at(mouse);
            if (Math.abs(mouse.x - startScreen.x) + Math.abs(mouse.y - startScreen.y) > 3)
                dragged = true;
            switch (layer.tool) {
            case "sketch":
                stroke.push(p);
                live.annotation = Markup.inkFrom([stroke], layer.host.styleBase());
                break;
            case "area":
                layer.host.area = {
                    page: layer.page,
                    x: Math.max(0, Math.min(start.x, p.x)), y: Math.max(0, Math.min(start.y, p.y)),
                    w: Math.min(layer.width / layer.zoom, Math.max(start.x, p.x)) - Math.max(0, Math.min(start.x, p.x)),
                    h: Math.min(layer.height / layer.zoom, Math.max(start.y, p.y)) - Math.max(0, Math.min(start.y, p.y))
                };
                break;
            case "alpha":
                // Dragging away from where it was pressed takes in more colours, as in Preview.
                if (layer.editor && dragged) {
                    const reach = Math.hypot(mouse.x - startScreen.x, mouse.y - startScreen.y);
                    layer.editor.choose(Qt.point(Math.floor(start.x), Math.floor(start.y)), 12 + reach / 2.5);
                }
                break;
            default:
                if (layer.forPdf && dragged) {
                    layer.host.selectedId = "";
                    layer.host.selectText(layer.page, start, p);

                }
            }
        }
        onReleased: {
            switch (layer.tool) {
            case "sketch":
                if (stroke.length > 0)
                    layer.host.addAnnotation(Markup.inkFrom([stroke], layer.host.styleBase()), false);
                stroke = [];
                live.annotation = ({});
                break;
            case "area":
                if (!layer.host.area || layer.host.area.w * layer.zoom < 3 || layer.host.area.h * layer.zoom < 3)
                    layer.host.area = null;
                break;
            case "alpha":
                break;
            default:
                if (layer.forPdf && dragged && layer.host.highlighting)
                    layer.host.highlightSelection();
            }
        }
    }

    // A sketch while it is drawn.
    MarkupShape {
        id: live
        visible: annotation.kind === "ink"
        x: (annotation.x || 0) * layer.zoom - pad
        y: (annotation.y || 0) * layer.zoom - pad
        width: (annotation.w || 0) * layer.zoom + 2 * pad
        height: (annotation.h || 0) * layer.zoom + 2 * pad
        zoom: layer.zoom
        pad: ((annotation.width || 1) + 2) * layer.zoom
        annotation: ({})
    }

    // The part chosen with Rectangular Selection: a dashed line round it, as Preview draws.
    Shape {
        id: areaShape
        readonly property var area: layer.host.area && layer.host.area.page === layer.page ? layer.host.area : null
        readonly property var outline: [Qt.point(0, 0), Qt.point(width, 0), Qt.point(width, height), Qt.point(0, height), Qt.point(0, 0)]
        visible: layer.interactive && area !== null
        x: area ? area.x * layer.zoom : 0
        y: area ? area.y * layer.zoom : 0
        width: area ? area.w * layer.zoom : 0
        height: area ? area.h * layer.zoom : 0
        ShapePath {
            strokeColor: "white"
            strokeWidth: 1
            fillColor: Qt.rgba(0, 0, 0, 0.06)
            PathPolyline { path: areaShape.outline }
        }
        ShapePath {
            strokeColor: "black"
            strokeWidth: 1
            fillColor: "transparent"
            strokeStyle: ShapePath.DashLine
            dashPattern: [3, 3]
            PathPolyline { path: areaShape.outline }
        }
    }

    // ---- the shapes, sketches, text boxes and notes ------------------------------------

    Repeater {
        model: layer.mine.filter(a => a.kind !== "highlight")
        delegate: Item {
            id: holder

            required property var modelData
            readonly property var a: modelData
            readonly property bool movable: !Markup.isMarkup(a.kind)
            readonly property real pad: ((a.width || 1) + (a.kind === "arrow" ? 4 * (a.width || 1) + 6 : 0) + 2) * layer.zoom
            readonly property bool editing: layer.host.editingId === a.id
            // How far it has been dragged, until it is let go (a change to the annotations
            // would make this item again under the pointer).
            property point shift: Qt.point(0, 0)

            x: a.x * layer.zoom - pad + shift.x
            y: a.y * layer.zoom - pad + shift.y
            width: a.w * layer.zoom + 2 * pad
            height: a.h * layer.zoom + 2 * pad

            MarkupShape {
                anchors.fill: parent
                visible: !holder.editing || !layer.interactive
                annotation: holder.a
                zoom: layer.zoom
                pad: holder.pad
            }

            // Whether a point of the item is on the annotation: inside a box or a filled
            // shape, or near a line or a sketch's stroke.
            QtObject {
                id: shapeMask
                function contains(point: point): bool {
                    const a = holder.a;
                    const x = (point.x - holder.pad) / layer.zoom + a.x;
                    const y = (point.y - holder.pad) / layer.zoom + a.y;
                    const near = ((a.width || 1) / 2 + 4) / Math.min(1, layer.zoom);
                    const toSegment = (p, q) => {
                        const dx = q.x - p.x, dy = q.y - p.y;
                        const t = Math.max(0, Math.min(1, ((x - p.x) * dx + (y - p.y) * dy) / Math.max(1e-6, dx * dx + dy * dy)));
                        return Math.hypot(x - (p.x + t * dx), y - (p.y + t * dy));
                    };
                    if (Markup.isLine(a.kind)) {
                        const e = Markup.ends(a);
                        return toSegment(e[0], e[1]) <= near;
                    }
                    if (a.kind === "ink") {
                        for (const s of a.strokes) {
                            for (let i = 0; i + 1 < s.length; i += 2) {
                                const p = Qt.point(a.x + s[i] * a.w, a.y + s[i + 1] * a.h);
                                const q = i + 3 < s.length ? Qt.point(a.x + s[i + 2] * a.w, a.y + s[i + 3] * a.h) : p;
                                if (toSegment(p, q) <= near)
                                    return true;
                            }
                        }
                        return false;
                    }
                    return x >= a.x - near / 2 && x <= a.x + a.w + near / 2 && y >= a.y - near / 2 && y <= a.y + a.h + near / 2;
                }
            }

            MouseArea {
                anchors.fill: parent
                enabled: layer.interactive && holder.movable && layer.tool !== "sketch" && layer.tool !== "alpha" && !holder.editing
                containmentMask: shapeMask
                preventStealing: true
                cursorShape: Qt.ArrowCursor
                property point grab
                property var origin
                property bool dragged: false
                onPressed: (mouse) => {
                    layer.host.finishEditing();
                    layer.host.clearTextSelection();
                    layer.host.area = null;
                    layer.host.selectedId = holder.a.id;
                    layer.host.navigation.forceActiveFocusOnPages();
                    grab = mapToItem(layer, mouse.x, mouse.y);
                    origin = holder.a;
                    dragged = false;
                }
                onPositionChanged: (mouse) => {
                    if (!pressed)
                        return;
                    const p = mapToItem(layer, mouse.x, mouse.y);
                    const by = Qt.point(p.x - grab.x, p.y - grab.y);
                    if (!dragged && Math.abs(by.x) + Math.abs(by.y) < 3)
                        return;
                    dragged = true;
                    holder.shift = by;
                    layer.dragShift = by;
                }
                onReleased: {
                    if (!dragged)
                        return;
                    const moved = Markup.moved(origin, holder.shift.x / layer.zoom, holder.shift.y / layer.zoom);
                    Qt.callLater(() => {
                        layer.dragShift = Qt.point(0, 0);
                        layer.host.updateAnnotation(moved);
                    });
                }
                onClicked: {
                    if (holder.a.kind === "note")
                        layer.host.editingId = holder.a.id;
                }
                onDoubleClicked: {
                    if (holder.a.kind === "text" || holder.a.kind === "note")
                        layer.host.editingId = holder.a.id;
                }
            }

            // A text box's words, edited where they are.
            TextEdit {
                id: words
                visible: layer.interactive && holder.editing && holder.a.kind === "text"
                x: holder.pad
                y: holder.pad
                width: holder.a.w * layer.zoom
                padding: 4 * layer.zoom
                wrapMode: TextEdit.Wrap
                font.family: "Helvetica"
                font.pixelSize: Math.max(1, Math.round((holder.a.size || 14) * layer.zoom))
                color: holder.a.textColor || "black"
                selectionColor: layer.selectionColour
                selectedTextColor: color
                text: holder.a.text || ""
                onVisibleChanged: {
                    if (visible) {
                        text = holder.a.text || "";
                        forceActiveFocus();
                        selectAll();
                    }
                }
                Keys.onEscapePressed: layer.host.finishEditing()
                Rectangle {
                    anchors.fill: parent
                    z: -1
                    color: holder.a.fill || "transparent"
                    border.width: 1
                    border.color: Tokens.colors.accent
                }
                Connections {
                    target: layer.host
                    enabled: holder.editing && holder.a.kind === "text"
                    function onEditingFinishing() {
                        layer.host.setText(holder.a.id, words.text);
                    }
                }
            }
        }
    }

    // ---- the chosen shape's handles -------------------------------------------------------

    component Handle: Rectangle {
        id: handle
        // Which edges it moves (as Qt's), or for a line, which end (1 or 2).
        property int edges: 0
        property int end: 0
        width: 9
        height: 9
        radius: 4.5
        color: Tokens.colors.accent
        border.width: 1.5
        border.color: "white"
        MouseArea {
            anchors.fill: parent
            anchors.margins: -4
            preventStealing: true
            cursorShape: handle.end ? Qt.CrossCursor
                       : handle.edges === Qt.LeftEdge || handle.edges === Qt.RightEdge ? Qt.SizeHorCursor
                       : handle.edges === Qt.TopEdge || handle.edges === Qt.BottomEdge ? Qt.SizeVerCursor
                       : handle.edges === (Qt.TopEdge | Qt.LeftEdge) || handle.edges === (Qt.BottomEdge | Qt.RightEdge) ? Qt.SizeFDiagCursor
                       : Qt.SizeBDiagCursor
            property var origin
            onPressed: {
                origin = layer.chosen;
                layer.host.beginChange();
            }
            onPositionChanged: (mouse) => {
                if (!pressed || !origin)
                    return;
                const p = mapToItem(layer, mouse.x, mouse.y);
                const x = p.x / layer.zoom, y = p.y / layer.zoom;
                if (handle.end) {
                    const e = Markup.ends(origin);
                    layer.host.replaceAnnotation(handle.end === 1 ? Markup.withEnds(origin, Qt.point(x, y), e[1]) : Markup.withEnds(origin, e[0], Qt.point(x, y)));
                    return;
                }
                const b = Markup.copy(origin);
                let left = origin.x, top = origin.y, right = origin.x + origin.w, bottom = origin.y + origin.h;
                if (handle.edges & Qt.LeftEdge) left = Math.min(x, right - 4);
                if (handle.edges & Qt.RightEdge) right = Math.max(x, left + 4);
                if (handle.edges & Qt.TopEdge) top = Math.min(y, bottom - 4);
                if (handle.edges & Qt.BottomEdge) bottom = Math.max(y, top + 4);
                b.x = left; b.y = top; b.w = right - left; b.h = bottom - top;
                if (b.kind === "text")
                    b.h = preview.textBoxHeight(b.text || "", b.size || 14, b.w);
                layer.host.replaceAnnotation(b);
            }
        }
    }

    Item {
        id: handles
        readonly property var a: layer.chosen
        visible: layer.interactive && a !== null && layer.host.editingId !== (a ? a.id : "")
        x: layer.dragShift.x
        y: layer.dragShift.y
        // (Plain flags, so that the handles are not made again at every change.)
        readonly property bool sizable: a !== null && Markup.isSizable(a.kind)
        readonly property bool isLine: a !== null && Markup.isLine(a.kind)
        readonly property real edgeLeft: a ? a.x * layer.zoom : 0
        readonly property real edgeTop: a ? a.y * layer.zoom : 0
        readonly property real edgeRight: a ? (a.x + a.w) * layer.zoom : 0
        readonly property real edgeBottom: a ? (a.y + a.h) * layer.zoom : 0

        // A note chosen: a ring round it.
        Rectangle {
            visible: handles.a !== null && handles.a.kind === "note"
            x: handles.edgeLeft - 3
            y: handles.edgeTop - 3
            width: handles.edgeRight - handles.edgeLeft + 6
            height: handles.edgeBottom - handles.edgeTop + 6
            radius: 5
            color: "transparent"
            border.width: 2
            border.color: Tokens.colors.accent
        }

        Repeater {
            model: handles.sizable ? [
                Qt.TopEdge | Qt.LeftEdge, Qt.TopEdge, Qt.TopEdge | Qt.RightEdge, Qt.RightEdge,
                Qt.BottomEdge | Qt.RightEdge, Qt.BottomEdge, Qt.BottomEdge | Qt.LeftEdge, Qt.LeftEdge] : []
            delegate: Handle {
                required property int modelData
                edges: modelData
                x: ((modelData & Qt.LeftEdge) ? handles.edgeLeft : (modelData & Qt.RightEdge) ? handles.edgeRight : (handles.edgeLeft + handles.edgeRight) / 2) - width / 2
                y: ((modelData & Qt.TopEdge) ? handles.edgeTop : (modelData & Qt.BottomEdge) ? handles.edgeBottom : (handles.edgeTop + handles.edgeBottom) / 2) - height / 2
            }
        }
        Repeater {
            model: handles.isLine ? [1, 2] : []
            delegate: Handle {
                required property int modelData
                readonly property point p: Markup.ends(handles.a)[modelData - 1]
                end: modelData
                x: p.x * layer.zoom - width / 2
                y: p.y * layer.zoom - height / 2
            }
        }
    }

    // ---- a note, open ---------------------------------------------------------------------

    Rectangle {
        id: noteBubble
        readonly property var a: layer.host.editingId !== "" && layer.chosen && layer.chosen.kind === "note" && layer.chosen.id === layer.host.editingId ? layer.chosen : null
        visible: layer.interactive && a !== null
        x: a ? Math.min(layer.width - width, (a.x + a.w) * layer.zoom + 6) : 0
        y: a ? a.y * layer.zoom : 0
        width: 200
        height: Math.max(90, noteText.contentHeight + 20)
        radius: 6
        color: "#fdf3a8"
        border.width: 1
        border.color: "#d6b43c"

        TextEdit {
            id: noteText
            anchors.fill: parent
            anchors.margins: 10
            wrapMode: TextEdit.Wrap
            font.pixelSize: Tokens.calloutRegular.pixelSize
            color: "#1d1d1f"
            selectionColor: layer.selectionColour
            selectedTextColor: color
            onVisibleChanged: {
                if (visible && noteBubble.a) {
                    text = noteBubble.a.text || "";
                    forceActiveFocus();
                    cursorPosition = text.length;
                }
            }
            Keys.onEscapePressed: layer.host.finishEditing()
            Connections {
                target: layer.host
                enabled: noteBubble.visible
                function onEditingFinishing() {
                    if (noteBubble.a)
                        layer.host.setText(noteBubble.a.id, noteText.text);
                }
            }
        }
    }
}
