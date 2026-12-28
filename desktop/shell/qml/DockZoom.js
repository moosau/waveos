.pragma library

// How the Dock grows under the pointer: WaveOS's way.
//
// The dock at rest is a line of places, each a start and a width. Magnifying stretches
// that line around the pointer: a place at distance d from the pointer is scaled by
//
//     1 + a * (1 + cos(pi * d / reach)) / 2        for |d| < reach, 1 beyond it,
//
// a raised cosine, and every place is pushed away from the pointer by all the growth
// between it and the pointer, which is that curve summed up from 0 to d:
//
//     shift(d) = a * (d + (reach / pi) * sin(pi * d / reach)) / 2
//
// So the point under the pointer never moves, an item's new start and end are its old
// ones shifted, its size is what lies between them, and nothing overlaps. Beyond the
// reach the shift is always the same, a * reach / 2: the two ends of the dock stand
// still while the pointer moves about its middle, and the room the dock needs is known
// before it is ever magnified.
//
// What a dock (Dock.qml) has to offer: tile, spacing, separatorSize,
// restStart, firstAfterIndex, recentStart, zoomAmount, zoomReach, zoomProgress and pointerAt.

// How far a place at this distance from the pointer is pushed, for a growth of 1.
function shift(distance, reach) {
    const d = Math.min(Math.abs(distance), reach);
    const pushed = 0.5 * (d + (reach / Math.PI) * Math.sin(Math.PI * d / reach));
    return distance < 0 ? -pushed : pushed;
}

// The growth at the pointer itself that makes an icon centred under the pointer grow by
// exactly the amount asked for. An icon's size is the curve's average over its width,
// a little less than the curve's peak.
function amplitude(dock) {
    const size = dock.tile;
    const reach = dock.zoomReach;
    if (!(dock.zoomAmount > 0) || !(reach > 0) || !(size > 0)) {
        return 0;
    }
    return dock.zoomAmount * size / (2 * shift(size / 2, reach));
}

// The most either end of the dock is ever pushed outward.
function maxShift(dock) {
    return amplitude(dock) * dock.zoomReach / 2;
}

// Where a place of the resting dock is now.
function mapped(dock, position) {
    if (!dock) {
        return position;
    }
    const pointer = dock.pointerAt;
    const progress = dock.zoomProgress;
    if (pointer < 0 || !(progress > 0)) {
        return position;
    }
    return position + progress * amplitude(dock) * shift(position - pointer, dock.zoomReach);
}

// Where the icon with this place in the dock starts when the dock is at rest. A
// separator stands before the icon numbered firstAfterIndex, and another before the
// one numbered recentStart when that is not -1; they are not counted.
function restStart(dock, index) {
    let position = dock.restStart + index * (dock.tile + dock.spacing);
    if (dock.recentStart >= 0 && index >= dock.recentStart) {
        position += dock.separatorSize + dock.spacing;
    }
    if (index >= dock.firstAfterIndex) {
        position += dock.separatorSize + dock.spacing;
    }
    return position;
}

// Where the room of the separator before the icon with this place starts, at rest.
function separatorStart(dock, index) {
    return restStart(dock, index) - dock.separatorSize - dock.spacing;
}

// Where that icon starts now.
function itemPosition(dock, index) {
    if (!dock) {
        return 0;
    }
    return mapped(dock, restStart(dock, index));
}

// How many times its resting size that icon is now.
function calculateZoomFactor(dock, index) {
    if (!dock || !(dock.tile > 0)) {
        return 1.0;
    }
    const start = restStart(dock, index);
    return (mapped(dock, start + dock.tile) - mapped(dock, start)) / dock.tile;
}

// Fit the plate including both dividers and the displacement at full zoom.
// A tiny edge can require tiles smaller than the preferred minimum.
function fitTile(requested, length, count, zoom) {
    for (let size = Math.floor(requested); size > 1; --size) {
        const gap = Math.round(size * 3 / 50);
        const reach = 3.8 * (size + gap);
        const growth = maxShift({ tile: size, zoomAmount: zoom, zoomReach: reach });
        const width = count * (size + gap) + 2 * Math.round(size * 21 / 50) + gap;
        if (width + 2 * growth + 19 * size / 50 + 2 <= length)
            return size;
    }
    return 1;
}
