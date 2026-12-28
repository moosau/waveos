pragma Singleton
import QtQuick
import WaveOS.Design

// Font Book's own layout figures, in points, measured from the design (at 2x).
// Every colour, font and control comes from
// WaveOS.Design; the tiles' colours are Font Book's own.
QtObject {
    readonly property int windowWidth: 1000
    readonly property int windowHeight: 650
    readonly property int windowMinimumWidth: 640
    readonly property int windowMinimumHeight: 400
    readonly property int resizeEdge: 6

    readonly property real controlsCentre: WindowMetrics.toolbarCenter
    readonly property int controlsX: WindowMetrics.controlsInset

    // The toolbar: 52 tall; the title 12 after the sidebar's edge, "362 typefaces" under it;
    // at the end, each on its capsule of glass: the view buttons, the size slider between
    // − and + with Info after it, and the search field, 260 wide, 8 from the edge.
    readonly property int toolbarHeight: WindowMetrics.toolbarHeight
    readonly property int toolbarSize: Design.Large
    readonly property int titleGap: 12
    readonly property int searchWidth: 259
    readonly property int sliderWidth: 63
    readonly property int sliderButton: 24
    readonly property int toolbarEnd: 8
    readonly property int groupGap: 10

    // The sidebar: its glass 150 wide inside the kit's margin.
    readonly property int sidebarWidth: 150
    // Under the panel's own room (18 from the window's top): the first heading is centred
    // 61.5 down, straight under the buttons.
    readonly property real sidebarTop: 19.5

    // The grid: tiles 115 square, 20 apart, a row every 167 (the name under the tile), the
    // first 17 in from the sidebar and 26 under the toolbar; "Aa" 60 point; "1 style" 11
    // point grey 15 above the tile's foot; the name 11 point, its middle 15 under the tile.
    readonly property int tileSize: 115
    readonly property int tileGap: 20
    readonly property int tileNameRoom: 52
    readonly property int tileNameSize: 11
    readonly property int tileStyleSize: 10
    readonly property int gridSide: 17
    readonly property int gridTop: 26
    readonly property int tileRadius: 13
    readonly property color tileLight: "#ffffff"
    readonly property color tileDark: "#2c2c2e"
    readonly property color tileRimLight: Qt.rgba(0, 0, 0, 0.07)
    readonly property color tileRimDark: Qt.rgba(1, 1, 1, 0.08)

    // The list: families 230 wide at the left, the preview filling the rest.
    readonly property int listWidth: 250
    readonly property int rowHeight: 24

    // The text samples are drawn in.
    readonly property string pangram: "The quick brown fox jumps over the lazy dog."
    readonly property string alphabet: "ABCDEFGHIJKLM\nNOPQRSTUVWXYZ\nabcdefghijklm\nnopqrstuvwxyz\n1234567890"

    function sym(name) {
        return "qrc:/qt/qml/WaveOSFontBook/icons/" + name + ".svg";
    }
}
