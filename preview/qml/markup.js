.pragma library

// What the markup's annotations are made of, and how they are moved and sized: shared by
// the window (which keeps them) and the layers that draw them on a page or a picture. An
// annotation is a plain object (src/Annotations.h lists its fields); every change makes a
// new one, so that the window's history can keep the old.

// Highlight colours, as Preview's highlighter menu has them, and the colour of an
// underline or strike-through (measured from the design reference).
var highlightColours = [
    { name: "Yellow", value: "#f8d06a" },
    { name: "Green", value: "#80c16d" },
    { name: "Blue", value: "#7fb5ef" },
    { name: "Pink", value: "#f39ab7" },
    { name: "Purple", value: "#c49bea" }
];
var lineColour = "#e5483d";

// The colours the Border Color and Fill Color menus offer.
var colours = [
    { name: "Black", value: "#000000" }, { name: "White", value: "#ffffff" },
    { name: "Red", value: "#ff3b30" }, { name: "Orange", value: "#ff9500" },
    { name: "Yellow", value: "#ffcc00" }, { name: "Green", value: "#34c759" },
    { name: "Blue", value: "#007aff" }, { name: "Purple", value: "#af52de" },
    { name: "Grey", value: "#8e8e93" }
];

// A colour as #rrggbb, its alpha dropped (Qt writes #aarrggbb for a colour that has one).
function hexOf(c) {
    return "#" + [c.r, c.g, c.b].map(v => Math.round(v * 255).toString(16).padStart(2, "0")).join("");
}

function newId() {
    return "wos-" + Date.now().toString(36) + "-" + Math.floor(Math.random() * 1e9).toString(36);
}

function isMarkup(kind) {
    return kind === "highlight" || kind === "underline" || kind === "strikeout";
}

// Kinds that can be dragged by a corner to a new size.
function isSizable(kind) {
    return kind === "rect" || kind === "roundrect" || kind === "oval" || kind === "polygon"
        || kind === "ink" || kind === "text";
}

function isLine(kind) {
    return kind === "line" || kind === "arrow";
}

function copy(a) {
    return Object.assign({}, a);
}

function moved(a, dx, dy) {
    const b = copy(a);
    b.x = a.x + dx;
    b.y = a.y + dy;
    return b;
}

// A line's two ends on the page.
function ends(a) {
    const p = a.points || [0, 0, 1, 1];
    return [Qt.point(a.x + p[0] * a.w, a.y + p[1] * a.h), Qt.point(a.x + p[2] * a.w, a.y + p[3] * a.h)];
}

// A line with new ends: its box round them, and the ends as fractions of it.
function withEnds(a, p, q) {
    const b = copy(a);
    let x0 = Math.min(p.x, q.x), y0 = Math.min(p.y, q.y);
    let w = Math.abs(p.x - q.x), h = Math.abs(p.y - q.y);
    if (w < 1) { x0 -= 0.5; w = 1; }
    if (h < 1) { y0 -= 0.5; h = 1; }
    b.x = x0; b.y = y0; b.w = w; b.h = h;
    b.points = [(p.x - x0) / w, (p.y - y0) / h, (q.x - x0) / w, (q.y - y0) / h];
    return b;
}

// A sketch's strokes (each a list of points on the page) as an annotation.
function inkFrom(strokes, base) {
    let x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9;
    for (const s of strokes)
        for (const p of s) {
            x0 = Math.min(x0, p.x); y0 = Math.min(y0, p.y);
            x1 = Math.max(x1, p.x); y1 = Math.max(y1, p.y);
        }
    let w = x1 - x0, h = y1 - y0;
    if (w < 1) { x0 -= 0.5; w = 1; }
    if (h < 1) { y0 -= 0.5; h = 1; }
    const a = copy(base);
    a.kind = "ink";
    a.x = x0; a.y = y0; a.w = w; a.h = h;
    a.strokes = strokes.map(s => {
        const flat = [];
        for (const p of s)
            flat.push((p.x - x0) / w, (p.y - y0) / h);
        return flat;
    });
    return a;
}

// A star's and a hexagon's corners, as fractions of the box.
function starPoints() {
    const out = [];
    for (let i = 0; i < 10; ++i) {
        const angle = -Math.PI / 2 + i * Math.PI / 5;
        const r = i % 2 === 0 ? 0.5 : 0.2;
        out.push(0.5 + r * Math.cos(angle), 0.53 + r * Math.sin(angle) * 1.05);
    }
    return out;
}
function hexagonPoints() {
    const out = [];
    for (let i = 0; i < 6; ++i) {
        const angle = -Math.PI / 2 + i * Math.PI / 3;
        out.push(0.5 + 0.5 * Math.cos(angle), 0.5 + 0.5 * Math.sin(angle));
    }
    return out;
}

// The box round a highlight's lines (x, y, w, h after one another).
function quadBounds(quads) {
    let x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9;
    for (let i = 0; i + 3 < quads.length; i += 4) {
        x0 = Math.min(x0, quads[i]); y0 = Math.min(y0, quads[i + 1]);
        x1 = Math.max(x1, quads[i] + quads[i + 2]); y1 = Math.max(y1, quads[i + 1] + quads[i + 3]);
    }
    return Qt.rect(x0, y0, x1 - x0, y1 - y0);
}

// Whether a point of the page is on one of a highlight's lines.
function hitsQuads(quads, x, y) {
    for (let i = 0; i + 3 < quads.length; i += 4)
        if (x >= quads[i] && x <= quads[i] + quads[i + 2] && y >= quads[i + 1] && y <= quads[i + 1] + quads[i + 3])
            return true;
    return false;
}

// What the sidebar and the inspector call each kind.
function kindName(kind) {
    return ({
        highlight: "Highlight", underline: "Underline", strikeout: "Strikethrough", note: "Note",
        ink: "Sketch", rect: "Rectangle", roundrect: "Rounded Rectangle", oval: "Oval",
        line: "Line", arrow: "Arrow", polygon: "Shape", text: "Text"
    })[kind] || "Annotation";
}
