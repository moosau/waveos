pragma Singleton
import QtQuick

// Stickies' look, measured from the design (at 2 pixels a point): a note is a
// plain rectangle with square corners and a dark hairline round it, 353
// by 260 at first; the note in use has a title bar 12 high, a deeper shade of its colour,
// with the close box at its left and the zoom and collapse boxes at its right; the others
// show none, only their colour. The text is Helvetica 12, 11 in from the left and 8 under
// the title bar. Yellow and Blue are measured there; the other colours are Stickies' own
// pastels, their title bars deepened as Yellow's is.
QtObject {
    readonly property int titleHeight: 12
    readonly property int boxSize: 8
    readonly property int textInset: 11
    readonly property int textTop: 8
    readonly property int fontSize: 12
    readonly property int minimumWidth: 120
    readonly property int minimumHeight: 60

    readonly property var colors: ({
        yellow: { body: "#FCF4A7", title: "#FBEB61", name: "Yellow" },
        blue: { body: "#BCF2FD", title: "#93E5FA", name: "Blue" },
        green: { body: "#C8F7B4", title: "#A6EE88", name: "Green" },
        pink: { body: "#FFCBE3", title: "#FFA9D1", name: "Pink" },
        purple: { body: "#DACBFF", title: "#C3ACFF", name: "Purple" },
        gray: { body: "#EDEDED", title: "#D9D9D9", name: "Gray" }
    })
    readonly property var order: ["yellow", "blue", "green", "pink", "purple", "gray"]

    // The hairline round a note, outside it, a little over a quarter darker than what is
    // behind; the title bar's boxes, 15% darker than the bar: the close box 12 from the
    // note's left, zoom 24 and collapse 12 from its right, each 2 under its top.
    readonly property real rim: 0.28
    readonly property color boxInk: Qt.rgba(0, 0, 0, 0.15)
    readonly property int closeX: 12
    readonly property int zoomEnd: 24
    readonly property int collapseEnd: 12
    readonly property int boxTop: 2
    readonly property real translucentOpacity: 0.78
}
