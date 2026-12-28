.pragma library

// The kinds of widget there are and the sizes each comes in, as the design reference offers them, for
// the desktop, Notification Center and the gallery that adds to both. `source` is the app
// the gallery's sidebar files a kind under; `plate` what the widget lies on: the darkened
// glass, a white card, the sky (Weather) or its own picture (Photos); `editable`, whether it
// has options of its own to set (WidgetEditor.qml).
//
// Only what WaveOS can show for real is here: Notes, Reminders and the Calendar's events
// wait for apps that keep them.
const kinds = [
    { kind: "clock", name: "Clock", source: "Clock", plate: "glass", sizes: ["small"], editable: true,
      about: "The time, on a clock face." },
    { kind: "worldclock", name: "World Clock", source: "Clock", plate: "glass", sizes: ["small", "medium"], editable: true,
      about: "The time in cities around the world." },
    { kind: "digital", name: "Digital Clock", source: "Clock", plate: "glass", sizes: ["small", "medium"],
      about: "The time, in figures." },
    { kind: "calendar", name: "Calendar", source: "Calendar", plate: "card", sizes: ["small", "medium"],
      about: "This month, with today marked." },
    { kind: "date", name: "Date", source: "Calendar", plate: "card", sizes: ["small"],
      about: "Today’s day and date." },
    { kind: "batteries", name: "Batteries", source: "Batteries", plate: "glass", sizes: ["small", "medium"],
      about: "How charged this computer and your Bluetooth devices are." },
    { kind: "weather", name: "Weather", source: "Weather", plate: "weather", sizes: ["small", "medium"], editable: true,
      about: "The weather where you are, now and over the next hours." },
    { kind: "photos", name: "Photos", source: "Photos", plate: "photo", sizes: ["small", "medium", "large"],
      about: "A picture from your Pictures folder, a different one each day." }
];

function kindOf(kind) {
    return kinds.find(k => k.kind === kind);
}

// The apps there are widgets from, for the gallery's sidebar, by name.
function sources() {
    const names = [];
    for (const k of kinds) {
        if (names.indexOf(k.source) < 0) {
            names.push(k.source);
        }
    }
    return names.sort();
}

function sizeName(size) {
    return size === "large" ? "Large" : size === "medium" ? "Medium" : "Small";
}

// How many of the grid's cells a widget of `size` takes, across and down: a medium one is
// two small ones abreast, a large one two by two, as on WaveOS. A widget written before
// there were sizes has none, and is small.
function span(size) {
    return size === "large" ? { w: 2, h: 2 } : size === "medium" ? { w: 2, h: 1 } : { w: 1, h: 1 };
}

// Whether a widget of `size` can lie with its first cell at (column, row) on a grid of
// `columns` by `rows`, among `placed` ({kind, column, row, size}), leaving out the one at
// `ignore`. The columns are counted as the grid counts them; a wider widget takes the
// columns after its first.
function fits(placed, column, row, size, columns, rows, ignore) {
    const s = span(size);
    if (column < 0 || row < 0 || column + s.w > columns || row + s.h > rows) {
        return false;
    }
    for (let i = 0; i < placed.length; i++) {
        if (i === ignore) {
            continue;
        }
        const o = placed[i];
        const t = span(o.size);
        if (column < o.column + t.w && o.column < column + s.w && row < o.row + t.h && o.row < row + s.h) {
            return false;
        }
    }
    return true;
}

// The first place a widget of `size` fits, row by row, trying the columns in `order`; null
// where there is none.
function firstFree(placed, size, columns, rows, order) {
    for (let row = 0; row < rows; row++) {
        for (const column of order) {
            if (fits(placed, column, row, size, columns, rows, -1)) {
                return { column: column, row: row };
            }
        }
    }
    return null;
}

// `placed` with the widget at `index` moved to (column, row): where it fits, it goes; where
// a widget of the same size lies just there, the two change places. Otherwise null, and it
// stays where it was.
function moved(placed, index, column, row, columns, rows) {
    const out = placed.map(w => Object.assign({}, w));
    const self = out[index];
    if (fits(out, column, row, self.size, columns, rows, index)) {
        self.column = column;
        self.row = row;
        return out;
    }
    const other = out.findIndex((w, i) => i !== index && w.column === column && w.row === row
                                && span(w.size).w === span(self.size).w && span(w.size).h === span(self.size).h);
    if (other < 0) {
        return null;
    }
    out[other].column = self.column;
    out[other].row = self.row;
    self.column = column;
    self.row = row;
    return out;
}

// `placed` with the widget at `index` made `size`: where it is if it still fits there, else
// in the first place it fits; null where it fits nowhere.
function resized(placed, index, size, columns, rows, order) {
    const out = placed.map(w => Object.assign({}, w));
    const self = out[index];
    if (fits(out, self.column, self.row, size, columns, rows, index)) {
        self.size = size;
        return out;
    }
    const others = out.filter((w, i) => i !== index);
    const place = firstFree(others, size, columns, rows, order);
    if (!place) {
        return null;
    }
    self.size = size;
    self.column = place.column;
    self.row = place.row;
    return out;
}

// Keep the default arrangement within the work area, even at narrow resolutions.
// The starter image uses a bundled landscape. Only explicitly added photo
// widgets may display the account's Pictures folder.
function desktopDefaults(columns, rows) {
    if (columns < 1 || rows < 1)
        return [];
    const cells = [{kind: "calendar", column: columns - 1, row: 0, size: "small"}];
    if (columns > 1 || rows > 1)
        cells.push({kind: "weather", column: Math.max(0, columns - 2), row: columns > 1 ? 0 : 1, size: "small"});
    if (columns > 1 && rows > 1)
        cells.push({kind: "photos", column: columns - 2, row: 1, size: "medium", options: {landscape: true}});
    return cells;
}

// Keep the saved layout intact when the screen shrinks. Off-screen cells go
// into vacant slots first. Preserve overflow across edits on smaller screens.
function arrange(saved, columns, rows, order) {
    const cells = [], waiting = [], overflow = [];
    for (const item of saved) {
        if (fits(cells, item.column, item.row, item.size, columns, rows, -1))
            cells.push(item);
        else
            waiting.push(item);
    }
    for (const item of waiting) {
        const place = firstFree(cells, item.size, columns, rows, order);
        if (place)
            cells.push(Object.assign({}, item, place));
        else
            overflow.push(item);
    }
    return {cells, overflow};
}
