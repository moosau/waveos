import QtQuick
import WaveOSShell
import "WidgetCatalog.js" as Catalog

// Both surfaces edit the same kind of grid. Keep the coordinate transforms
// and the choice of starting widgets in the view that owns the screen.
WidgetLayout {
    id: board

    required property int columns
    required property int rows
    required property var order
    required property var initial
    readonly property var arrangement: Catalog.arrange(placed ? widgets : initial, columns, rows, order)
    readonly property var cells: arrangement.cells

    function store(next) {
        if (next)
            save(next.concat(arrangement.overflow));
    }

    function add(kind, size) {
        const place = Catalog.firstFree(cells, size, columns, rows, order);
        if (place)
            addAt(kind, size, place.column, place.row);
    }

    function fitsAt(column, row, size) {
        return Catalog.fits(cells, column, row, size, columns, rows, -1);
    }

    function addAt(kind, size, column, row) {
        if (fitsAt(column, row, size))
            store(cells.concat([{kind, size, column, row}]));
    }

    function remove(index) {
        if (cells[index])
            store(cells.filter((_, i) => i !== index));
    }

    function move(index, column, row) {
        if (cells[index])
            store(Catalog.moved(cells, index, column, row, columns, rows));
    }

    function resize(index, size) {
        if (cells[index])
            store(Catalog.resized(cells, index, size, columns, rows, order));
    }

    function setOptions(index, options) {
        if (!cells[index]) return;
        const next = cells.slice();
        next[index] = Object.assign({}, next[index], {options});
        store(next);
    }
}
