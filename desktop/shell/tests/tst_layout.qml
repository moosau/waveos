import "../qml/DockZoom.js" as Zoom
import QtQml
import "../qml/ControlGrid.js" as Grid
import "../qml/WidgetCatalog.js" as Widgets

QtObject {
    property int checks: 0
    function check(valid, message) {
        if (!valid)
            throw new Error(message);
        checks++;
    }
    Component.onCompleted: {
        try {
            for (const edge of [480, 720, 900, 1440, 3840]) {
                for (const count of [4, 16, 35, 60, 100]) {
                    for (const zoom of [0, 0.43, 1]) {
                        const size = Zoom.fitTile(128, edge, count, zoom);
                        const gap = Math.round(size * 3 / 50);
                        const growth = Zoom.maxShift({tile:size, zoomAmount:zoom, zoomReach:3.8 * (size + gap)});
                        const used = count * (size + gap) + 2 * Math.round(21 * size / 50) + gap + 0.38 * size;
                        check(size > 0 && used + 2 * growth <= edge, "magnified dock overflow");
                    }
                }
            }
            for (const power of [true, false]) {
                const ids = Grid.starter(power);
                const sizes = {network: "2x1", playing: "2x2", bluetooth: "2x1", battery: "2x1",
                               input: "2x1", focus: "2x1", display: "4x1", sound: "4x1"};
                const places = Grid.pack(ids.concat(ids), () => true, id => Grid.tileSize([sizes[id] || "1x1"]));
                check(places.length === ids.length, "duplicates");
                check(places[3].id === (power ? "battery" : "input"), "capability");
                check(places[3].row === 2 && places[3].column === 0, "row three");
                check(Grid.emptyCells(places, 6, "").length === 0, "gaps");
                check(Grid.emptyCells(places, 6, "playing").length === 4, "drag");
            }
            check(Grid.nearestSize(["2x2", "1x1"], 1, 1) === "1x1", "resize");
            check(Grid.tileSize(["2x1"], "invalid").w === 2, "invalid saved size");
            for (let cols = 1; cols <= 8; ++cols) {
                for (let rows = 1; rows <= 5; ++rows) {
                    const cells = Widgets.desktopDefaults(cols, rows);
                    check(cells.every((w, i) => Widgets.fits(cells, w.column, w.row, w.size, cols, rows, i)), "overlap");
                    check(cells.every(w => w.kind !== "photos" || w.options.landscape), "photo privacy");
                }
            }
            const saved = Widgets.desktopDefaults(8, 4);
            const small = Widgets.arrange(saved, 2, 1, [1, 0]);
            check(small.cells.length === 2 && small.overflow.length === 1, "preserve overflow");
            check(saved[0].column === 7, "do not mutate saved positions");
            const wide = Widgets.arrange(small.cells.concat(small.overflow), 8, 4, [0,1,2,3,4,5,6,7]);
            check(wide.cells.length === 3 && wide.overflow.length === 0, "restore overflow");
            check(wide.cells[2].options.landscape, "retain widget options");
            console.log("OK " + checks + " passed");
            Qt.quit();
        } catch (e) {
            console.error(e);
            Qt.exit(1);
        }
    }
}
