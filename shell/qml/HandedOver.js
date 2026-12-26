.pragma library

// What is typed on the bare desktop comes to Search in two ways at once: the first letters by
// way of the desktop, all of them so far each time, and the rest straight into the field, from
// when it has the keys. A letter that went by the desktop can arrive after one typed later.
//
//   field   what the field shows
//   before  what the desktop had handed over up to now ("" for nothing)
//   now     what it hands over
//
// Gives what the field is to show, or null to leave it as it is: once the start of it is not
// what was handed over any more, it is the person's own.
function merged(field, before, now) {
    if (!now.startsWith(before) || !field.startsWith(before)) {
        return null;
    }
    return now + field.slice(before.length);
}
