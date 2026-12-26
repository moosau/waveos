pragma Singleton
import QtQuick
import WaveOS.Design

// Dictionary's own layout figures, in points, measured from the design (at 2x):
// a window 690 by 628, the sidebar's
// glass 174.5 wide from 8 in, its rows 28 high from 52 down with their words 48.5 in; the
// title 13 after the glass with "33 found" under it, the search field at the toolbar's end
// 240 by 36; the sources as tabs 70 down, a hairline 87 down; the entry 33 in from the
// glass, its headword in a bold serif about 24 point with its middle 131 down, its
// pronunciation 18, the part of speech in grey 14, the senses in a serif of 15, 20 apart.
QtObject {
    readonly property int windowWidth: 720
    readonly property int windowHeight: 640
    readonly property int windowMinimumWidth: 520
    readonly property int windowMinimumHeight: 360
    readonly property int resizeEdge: 6

    readonly property real controlsCentre: 25.75
    readonly property int controlsX: 18
    readonly property int toolbarHeight: 52
    readonly property int toolbarSize: Design.Large
    readonly property int titleGap: 13
    readonly property int searchWidth: 240

    readonly property int sidebarWidth: 190
    readonly property int sidebarRowHeight: 28
    // The first row's top; a word's start, from the glass's edge.
    readonly property int sidebarTop: 52
    readonly property int sidebarLabelInset: 40
    // The word shown is on a deeper grey than a sidebar's place: (202, 204, 206) on 249.
    readonly property real sidebarSelection: 0.19
    // At most this many of a prefix's words are listed.
    readonly property int sidebarLimit: 300

    readonly property int tabsCentre: 70
    readonly property int tabsBottom: 87
    // The first tab 9 after the glass, each 20 high and 2 after the last, its name in 12
    // point 10 in from its ends; the chosen one's grey (223 on white).
    readonly property int tabsGap: 9
    readonly property int tabHeight: 20
    readonly property int tabSpacing: 2
    readonly property int tabSize: 12
    readonly property real tabFill: 0.125
    readonly property int entrySide: 33

    // The entry's type: a serif (P052 is URW's Palatino,
    // which the system has; Noto Serif where it has not).
    readonly property string serif: "P052"
    readonly property int headwordSize: 24
    readonly property int pronunciationSize: 18
    readonly property int partOfSpeechSize: 14
    readonly property int bodySize: 15
    // From one line of a sense to the next, and what a sense has over it beyond that.
    readonly property int bodyLine: 20
    readonly property int senseSpacing: 10

    function sym(name) {
        return "qrc:/qt/qml/WaveOSDictionary/icons/" + name + ".svg";
    }
}
