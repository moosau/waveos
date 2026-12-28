import QtQuick
import WaveOS.Design as D
import WaveOSShell

// A widget dragged out of the gallery on its way to its place, as on the design: the widget
// itself under the pointer, and where it would land on the grid shown under it; let go
// there, it is added. Let go on the gallery, or where it does not fit, it is not.
//
// Fill the widgets' window with it. `grid` is that window, which has the grid's cells in
// `gridArea` and answers nearest(x, y, size), widgetX(column, size), cellY(row),
// board.fitsAt(column, row, size) and board.addAt(kind, size, column, row).
Item {
    id: carrier

    property var grid
    property var gallery
    property date now: new Date()

    property string kind: ""
    property string size: "small"
    // Where in the widget it is held.
    property point grab
    // The cell it would land in, or null.
    property var cell: null
    readonly property bool active: kind !== ""

    anchors.fill: parent
    z: 20

    function begin(kind, size, point, grab) {
        carrier.size = size;
        carrier.grab = grab;
        carrier.kind = kind;
        move(point);
    }
    function move(point) {
        ghost.x = point.x - grab.x;
        ghost.y = point.y - grab.y;
        if (!grid || gallery.covers(point)) {
            cell = null;
            return;
        }
        const local = grid.gridArea.mapFromItem(null, ghost.x, ghost.y);
        const near = grid.nearest(local.x, local.y, size);
        cell = grid.board.fitsAt(near.column, near.row, size) ? near : null;
    }
    function end(point) {
        if (point.x >= 0) {
            move(point);
            if (cell) {
                grid.board.addAt(kind, size, cell.column, cell.row);
            }
        }
        kind = "";
        cell = null;
    }

    // Where it would land.
    D.SquircleRect {
        readonly property point at: carrier.cell && carrier.grid
            ? carrier.grid.gridArea.mapToItem(carrier, carrier.grid.widgetX(carrier.cell.column, carrier.size), carrier.grid.cellY(carrier.cell.row))
            : Qt.point(0, 0)
        visible: carrier.active && carrier.cell !== null
        x: at.x
        y: at.y
        width: WidgetMetrics.widgetWidth(carrier.size)
        height: WidgetMetrics.widgetHeight(carrier.size)
        radius: WidgetMetrics.widgetRadius
        color: Qt.rgba(1, 1, 1, 0.18)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.45)
    }
    // The widget itself, under the pointer.
    WidgetFace {
        id: ghost
        visible: carrier.active
        kind: carrier.active ? carrier.kind : ""
        size: carrier.size
        now: carrier.now
        maskInput: false
        blurred: false
        opacity: 0.92
        scale: 1.03
    }
}
