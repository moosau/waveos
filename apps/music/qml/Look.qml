pragma Singleton
import QtQuick
import WaveOS.Design

// Music's own layout figures; every font and control is WaveOS.Design's.
QtObject {
    readonly property int windowWidth: 1123
    readonly property int windowHeight: 713
    readonly property int windowMinimumWidth: 720
    readonly property int windowMinimumHeight: 460
    readonly property int resizeEdge: 6

    // Music's own tint, its red, in place of the system's accent (measured on Music's
    // sidebar, Play and Shuffle: 250, 35, 59).
    readonly property color tint: "#FA233B"
    readonly property color tintDark: "#FF3B4E"

    // The sidebar: its glass ends 207 points in.
    readonly property int sidebarWidth: 200
    // Its first row's middle is 68 under the window's top, 2 lower than the kit's sidebar.
    readonly property int sidebarTop: 2
    // Back, a 36-point circle of glass whose middle is 26 under the window's top, its left
    // edge 1 after the sidebar. Search is 207 wide and ends 9 before the window's edge; the
    // album's More is another circle, 10 before it.
    readonly property int glassSize: WindowMetrics.actionSize
    readonly property real barCentre: WindowMetrics.toolbarCenter
    readonly property int backX: 1
    readonly property int barEnd: 9
    readonly property int searchWidth: 207
    readonly property int barGap: 10

    // An album: its artwork 270 points square, 33 after the sidebar and 52 under the
    // window's top, corners of 12; its name 32 after the artwork; Play and Shuffle 130 by 36, 10 apart, 4 under the artwork's foot.
    readonly property int albumLeft: 33
    readonly property int albumTop: 52
    readonly property int albumArt: 270
    readonly property int albumArtRadius: 12
    readonly property int albumTextGap: 32
    readonly property int albumTitleSize: 26
    readonly property int albumDetailSize: 13
    readonly property int bigButtonWidth: 130
    readonly property int bigButtonHeight: 36
    readonly property int bigButtonGap: 10
    readonly property int bigButtonDrop: 4
    readonly property int bigButtonFontSize: WindowMetrics.body
    // How far above the artwork's middle the middle of the name, artist and genre is.
    readonly property real albumWordsRise: 13.5
    // Its songs: 20 under the artwork, 46 apart, in 13 point ("The Miracle (Of Joey Ramone)"
    // is 182 long there, 188 in Inter at 13 and 217 at 15); the number's middle 20 after the
    // artwork's left edge, the name 44, the time ending 44 before the list's right end and
    // the middle of More 20.75 before it. The list ends 46 before the window's edge.
    readonly property int tracksGap: 20
    readonly property int tracksRight: 46
    readonly property int trackTimeEnd: 44
    readonly property real trackMoreCentre: 20.75
    readonly property int trackHeight: 46
    readonly property int trackNumberX: 20
    readonly property int trackTitleX: 44
    readonly property int trackFontSize: WindowMetrics.body
    readonly property color buttonFillLight: "#ECECEC"

    // The grid of albums.
    readonly property int gridTileWidth: 180
    readonly property int gridGap: 20
    readonly property int gridTop: 64

    // The player: a capsule of glass 54 tall, its foot 19 above the window's, 700 wide in a
    // 1055-point window and in the middle of what is right of the sidebar's glass, which
    // ends 8 before the sidebar's room does.
    readonly property int playerHeight: 54
    readonly property real playerBottom: 19
    readonly property real playerShift: -4
    readonly property int playerInset: 70
    readonly property int playerMaxWidth: 820
    // Its buttons' middles from its left: Shuffle 22.75, Previous 50.25, Play 84, Next
    // 115.75, Repeat 143.25; from its right: Lyrics 137, Up Next 100, Output 62.75, Volume
    // 27.
    readonly property var playerLeft: [22.75, 50.25, 84, 115.75, 143.25]
    readonly property var playerRight: [137, 100, 62.75, 27]
    // How large each symbol is drawn, so that its ink is as wide as Music's: Shuffle 13.5,
    // Previous and Next 18.5, Play 18, Repeat 12.5, the note 25 high, Lyrics 19, Up Next 17,
    // Output 17.5, Volume 24.
    readonly property int shuffleSize: 17
    readonly property int skipSize: 25
    readonly property int playSize: 28
    readonly property real repeatSize: 17.5
    readonly property int noteSize: 28
    readonly property int lyricsSize: 21
    readonly property real queueSize: 20.5
    readonly property real outputSize: 22.5
    readonly property int volumeSize: 24
    // Lyrics, Up Next and Output are drawn a little paler than the volume (76 on 254, the
    // volume 38). A button with nothing to do is at half strength (142), and Shuffle and
    // Repeat fainter still while nothing plays (187).
    readonly property color playerTool: Qt.rgba(0, 0, 0, 0.7)
    readonly property color playerToolDark: Qt.rgba(1, 1, 1, 0.75)
    readonly property real playerIdle: 0.52

    // The panels at the right: Up Next and Lyrics.
    readonly property int panelWidth: 300

    function sym(name) {
        return "qrc:/symbols/" + name + ".svg";
    }
}
