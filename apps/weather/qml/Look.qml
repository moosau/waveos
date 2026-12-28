pragma Singleton
import QtQuick
import WaveOS.Design as Kit

// Weather's own layout figures, in points (a point is a pixel on WaveOS's screen), measured
// from the Weather screen. Everything is drawn white over the
// sky, as WaveOS's Weather is in either appearance.
QtObject {
    readonly property int windowWidth: 1049
    readonly property int windowHeight: 769
    readonly property int windowMinimumWidth: 620
    readonly property int windowMinimumHeight: 460
    readonly property int resizeEdge: 6

    // The traffic lights, where every WaveOS window with a sidebar has them.
    readonly property real controlsCentre: Kit.WindowMetrics.toolbarCenter
    readonly property int controlsX: Kit.WindowMetrics.controlsInset

    // The sidebar: tinted glass 8 inside the window's edge, 272 wide; the sidebar button's
    // middle 24 inside its right edge, its symbol 19.5 wide; the search field a dark capsule
    // under the traffic lights, 244 by 28 with its middle 70 down, its glass 17 in and its
    // words 31 in, in 13-point.
    readonly property int sidebarWidth: 272
    readonly property int sidebarMargin: Kit.WindowMetrics.sidebarMargin
    readonly property int sidebarButtonInset: 24
    readonly property real sidebarSymbol: 22.5
    readonly property int searchTop: 56
    readonly property int searchHeight: 28
    readonly property int searchSide: 14
    readonly property int searchGlyphCentre: 17
    readonly property int searchTextX: 31
    readonly property color searchFill: Qt.rgba(0, 0, 0, 0.3)
    readonly property int listSide: 10
    // The search's results: rows 32 apart, the first's middle 112 down, in 13 point ("Memphis,
    // TN United States" is 164 long there, 168 in Inter), 6 in from the chosen one's pale
    // pill, which is 32 tall and 10 in from the glass.
    readonly property int resultHeight: 32
    readonly property int resultTextSize: 13
    readonly property int resultTextX: 6
    // A place's card in the list: 92 tall, 8 apart, its corners 14.
    readonly property int cardHeight: 92
    readonly property int cardSpacing: 8
    readonly property int cardRadius: 14

    // The round glass button that adds the city shown (+), its middle 26 after the glass
    // and level with the traffic lights, 36 across.
    readonly property int addButtonSize: 36
    readonly property int addButtonGap: 0

    // The header: the place's name with its middle 88 down in 26 point, the temperature in
    // a thin 60 point with its middle 127 down, then what the weather is and the day's high
    // and low in 15 point, their middles 161 and 179 down.
    readonly property int nameCentre: 88
    readonly property int nameSize: 26
    readonly property int temperatureSize: 60
    readonly property int temperatureCentre: 127
    readonly property int conditionSize: 15
    readonly property int conditionCentre: 161
    readonly property int highLowCentre: 179
    readonly property int headerHeight: 230

    // The tiles: two columns 304 wide, 16 apart (one where the window is narrow, three where
    // it is wide), from 252 down, 48 in from the sidebar; their
    // corners 18, 10 of room inside, no line round them; a title in 10-point capitals, its
    // middle 17 down, over a hairline 35 down.
    readonly property int columnWidth: 304
    readonly property int tilesMargin: 48
    readonly property int columnMinimum: 250
    readonly property int tileGap: 16
    readonly property int tilesTop: 252
    readonly property int tileRadius: 18
    readonly property int tilePadding: 10
    readonly property int tileTitleSize: 10
    readonly property int tileTitleHeight: 35
    readonly property int smallTileHeight: 160

    // The hourly strip, at the top of the first column with the ten days under it: 144 tall,
    // as the air quality is; its sentence in 11 point, a hairline 31 down; a column every 54,
    // the first's middle 23 in; the hour's middle 54 down, the picture's 89, the
    // temperature's 125.
    readonly property int hourlyHeight: 144
    readonly property int hourlyTitleHeight: 31
    readonly property int hourlySummarySize: 11
    readonly property int hourTextCentre: 54
    readonly property int hourIconCentre: 89
    readonly property int hourValueCentre: 125
    readonly property int hourSpacing: 54
    // The ten days: a row every 43, the first's middle 57 down, in 15 point; the picture's
    // middle 89 in, the bar 4 tall from 160 to 260 (of 304).
    readonly property int dayRowHeight: 43
    readonly property int dayTextSize: 15
    // Air quality: the index in 17-point bold with its middle 46 down, its word in 13-point
    // at 66, the scale 4 tall at 88 and the sentence in 11-point from 107, its lines 14
    // apart. The scale runs from 0 to 500.
    readonly property int airHeight: 144
    readonly property int airIndexSize: 17
    readonly property int airIndexCentre: 46
    readonly property int airLevelCentre: 66
    readonly property int airBarTop: 88
    readonly property int airNoteTop: 107
    readonly property int airNoteLine: 14
    readonly property int airScale: 500
    readonly property int scaleHeight: 4

    // How the sky's surfaces are tinted: the sidebar, darker; a tile, a little darker.
    // Over a clear day's sky they take its blue: the sidebar 14,
    // 51, 86 all but whole (14, 55, 94 at its top and 25, 69, 112 at its foot) with a bright
    // blue rim, a tile bluer than the sky and not paler (45, 130, 206 where the sky is 81,
    // 145, 210), and titles and lows pale blue. Over the others they are WaveOS's.
    property bool clearDay: false
    readonly property color sidebarTint: clearDay ? Qt.rgba(14 / 255, 51 / 255, 86 / 255, 0.87) : Qt.rgba(0.03, 0.08, 0.17, 0.52)
    readonly property color sidebarRim: clearDay ? Qt.rgba(0, 0.44, 0.9, 0.8) : Qt.rgba(1, 1, 1, 0.1)
    readonly property color tileTint: clearDay ? Qt.rgba(0, 107 / 255, 200 / 255, 0.42) : Qt.rgba(0.0, 0.04, 0.14, 0.12)
    readonly property color hairline: Qt.rgba(1, 1, 1, 0.28)
    readonly property color secondary: Qt.rgba(1, 1, 1, 0.62)
    readonly property color titleInk: clearDay ? Qt.rgba(0.65, 0.84, 1, 0.75) : secondary

    function icon(name) {
        return "qrc:/qt/qml/WaveOSWeather/icons/" + name + ".svg";
    }
}
