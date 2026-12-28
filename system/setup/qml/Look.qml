pragma Singleton
import QtQuick
import WaveOS.Design as Kit

// How Setup is laid out: the sizes, places and timings that are Setup's own, in one place.
// One panel in the middle of the screen over the wallpaper, a sign and a few words on each
// step, a way back at the upper left and a button at the lower right to go on. The sizes
// are measured from the design. Every colour, type
// style and control is the design system's (WaveOS.Design: Tokens and its controls), not
// kept here.
QtObject {
    // Over the wallpaper, behind the panel: how much the wallpaper is blurred (0 to 1).
    // The panel is the design system's Sheet, which dims what is behind it.
    readonly property real backdropBlur: 1.0

    // The panel: its size, and the room inside its edge round the steps.
    readonly property int panelWidth: 830
    readonly property int panelHeight: 628
    readonly property int panelPadding: 44

    // A step: the column its words are in, the sign above them (its size, how far its
    // top is below the top of the step, and the room under it), the room between the
    // title and the words under it, and between those and what the step is about.
    readonly property int columnWidth: 470
    readonly property int signSize: 80
    readonly property int signTop: 41
    readonly property int signGap: 30
    readonly property int titleGap: 4
    readonly property int bodyGap: 24
    // The words under a step's title are set a little apart.
    readonly property real subtitleLineHeight: 1.2

    // The greeting, before the panel, over the whole screen: "hello"
    // written out in one white stroke over the wallpaper, a little darkened. The word is
    // drawn in a box of 550 by 215 (Hello.qml), shown this much larger, with a pen this
    // wide; it is written in this long, stays this long, and fades this quickly before it
    // is written again. Under it, after this much room, the welcome, and the button that
    // starts, this far under that.
    readonly property real helloScale: 1.2
    readonly property real helloPen: 9
    readonly property int helloWrite: Kit.Motion.greetingWrite
    readonly property var helloCurve: Kit.Motion.greetingCurve
    readonly property int helloStay: 6000
    readonly property int helloFade: Kit.Motion.greetingFade
    readonly property int helloGap: 34
    readonly property int helloButtonGap: 56
    readonly property real helloDim: 0.22

    // Accessibility: the four kinds of feature side by side, each a tile with its symbol
    // and its name; a tile's size, corners, symbol,
    // the room between them, and the sheet each opens.
    readonly property int accessTileWidth: 128
    readonly property int accessTileHeight: 112
    readonly property int accessTileRadius: 12
    readonly property int accessTileSymbol: 34
    readonly property int accessTileSpacing: 16
    readonly property int accessTileGap: 10
    readonly property int accessSheetWidth: 480

    // Wi-Fi: the networks in reach, in a box this tall that scrolls; a row's height, and
    // the room before a network's name and after its signs.
    readonly property int networkListHeight: 196
    readonly property int networkRowHeight: 36
    readonly property int networkInset: 14
    readonly property int networkSigns: 16
    readonly property int passwordSheetWidth: 400

    // Time Zone: the map, this wide (its height follows), the land on it (the label colour
    // at this much), the zones with the time of the one chosen (the accent at this much),
    // the pin on the city chosen, and the row under the map with the zone's name and the
    // field to find a city in. Under a step's words there are about 246 points to the
    // panel's buttons: the map, the room under it and the row fill them.
    readonly property int mapWidth: 512
    readonly property real mapLand: 0.13
    readonly property real mapBand: 0.32
    readonly property int pinSize: 12
    readonly property int pinRing: 2
    readonly property int mapGap: 12
    readonly property int cityFieldWidth: 240
    readonly property int cityListRows: 6
    readonly property int cityListRadius: 12
    readonly property int cityListPadding: 5
    readonly property int cityListGap: 4

    // The button that goes on: the design system's push button at its largest size, at
    // least this wide, this far from the panel's right and bottom edges; and the room
    // kept clear above it.
    readonly property int continueMinWidth: 132
    readonly property int buttonRight: 14
    readonly property int buttonBottom: 18
    readonly property int buttonClearance: 16
    // The way back, at the upper left of the panel: where its left edge is, and where
    // its middle is from the top.
    readonly property int backLeft: 22
    readonly property int backY: 38

    // The three looks to choose between (Light, Dark, Auto), each a small desktop, side
    // by side inside the panel, with the radio button that names it under it.
    readonly property int lookCardWidth: 200
    readonly property int lookCardHeight: 126
    readonly property int lookCardRadius: 12
    readonly property int lookCardSpacing: 24
    readonly property int lookCardLabelGap: 12
    // The ring round the chosen look: how far outside the picture, and how thick, chosen
    // or not.
    readonly property int lookCardRingGap: 4
    readonly property real lookCardRingChosen: 3
    readonly property real lookCardRingIdle: 1

    // Where things are: a settings form, wider than the column so that a line about each
    // fits on one line.
    readonly property int tipsWidth: 640

    // Motion, in milliseconds. One step pushes the last out to the side: the curve is the
    // six numbers Easing.BezierSpline takes, and stands in for a spring with no bounce
    // (response 0.45 s), which starts at once and settles slowly.
    readonly property int stepSlide: Kit.Motion.stepSlide
    readonly property var stepCurve: Kit.Motion.stepCurve
    readonly property int quick: Kit.Motion.instant
}
