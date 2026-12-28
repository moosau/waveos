.pragma library

function pack(ids, available, sizeOf) {
    const taken = [];
    const out = [];
    function fits(row, column, w, h) {
        for (let y = row; y < row + h; ++y) {
            for (let x = column; x < column + w; ++x) {
                if (taken[y] && taken[y][x]) {
                    return false;
                }
            }
        }
        return true;
    }
    const seen = new Set();
    for (const id of ids) {
        if (seen.has(id) || !available(id)) {
            continue;
        }
        const size = sizeOf(id);
        if (!Number.isInteger(size.w) || size.w < 1 || size.w > 4 || !Number.isInteger(size.h) || size.h < 1 || size.h > 4)
            continue;
        seen.add(id);
        let placed = false;
        for (let row = 0; !placed; ++row) {
            for (let column = 0; column + size.w <= 4 && !placed; ++column) {
                if (fits(row, column, size.w, size.h)) {
                    for (let y = row; y < row + size.h; ++y) {
                        taken[y] = taken[y] || [false, false, false, false];
                        for (let x = column; x < column + size.w; ++x) {
                            taken[y][x] = true;
                        }
                    }
                    out.push({ id: id, column: column, row: row, w: size.w, h: size.h });
                    placed = true;
                }
            }
        }
    }
    return out;
}

// Each row uses only controls backed by the local machine.
function starter(hasPower) {
    return ["network", "playing", "bluetooth", hasPower ? "battery" : "input",
            "overview", "desktop", "appearance", "screenshot", "focus", "display", "sound"];
}

function tileSize(choices, saved) {
    const size = choices.includes(saved) ? saved : choices[0];
    const [w, h] = size.split("x").map(Number);
    return { w, h };
}

function nearestSize(choices, width, height) {
    let best = choices[0];
    let distance = Infinity;
    for (const choice of choices) {
        const {w, h} = tileSize(choices, choice);
        const delta = Math.abs(w - width) + Math.abs(h - height);
        if (delta < distance) {
            best = choice;
            distance = delta;
        }
    }
    return best;
}

function emptyCells(placement, rows, dragged) {
    const cells = [];
    for (let row = 0; row < rows; ++row) {
        for (let column = 0; column < 4; ++column) {
            if (!placement.some(p => p.id !== dragged && row >= p.row && row < p.row + p.h
                    && column >= p.column && column < p.column + p.w))
                cells.push({column, row});
        }
    }
    return cells;
}
