pragma Singleton
import QtQuick

// How the installer's pages look: every colour, size and timing they use, in one place.
// It is WaveOS's Setup again (setup/qml/Look.qml in the repository): one dark panel in the
// middle of the screen over the wallpaper out of focus. The installer has no appearance
// to follow, so it is always the dark one.
QtObject {
    // The bar along the bottom, which is drawn apart from the pages.
    readonly property int barHeight: 84
    readonly property int barPadding: 56

    // Over the wallpaper, behind the panel.
    readonly property color backdropShade: Qt.rgba(0, 0, 0, 0.30)

    // The panel.
    readonly property color panel: Qt.rgba(0.11, 0.11, 0.12, 0.92)
    readonly property color panelBorder: Qt.rgba(1, 1, 1, 0.13)
    readonly property int panelWidth: 780
    readonly property int panelHeight: 600
    readonly property int panelRadius: 26
    readonly property int panelPadding: 44

    // Text
    readonly property color text: "#f5f5f5"
    readonly property color textDim: Qt.rgba(1, 1, 1, 0.58)
    readonly property color accent: "#0a84ff"
    readonly property color accentText: "#ffffff"
    readonly property color warning: "#ff9f0a"
    readonly property int titleSize: 30
    readonly property int subtitleSize: 15
    readonly property int textSize: 14
    readonly property int smallSize: 12

    // The picture at the top of a page.
    readonly property int badgeSize: 76

    // Fields, lists and the things inside the panel that can be pressed.
    readonly property color field: Qt.rgba(1, 1, 1, 0.09)
    readonly property color fieldBorder: Qt.rgba(1, 1, 1, 0.14)
    readonly property int fieldHeight: 36
    readonly property int fieldRadius: 10
    readonly property color list: Qt.rgba(0, 0, 0, 0.22)
    readonly property int listRadius: 14
    readonly property int rowHeight: 32
    readonly property int rowRadius: 8
    readonly property color rowHover: Qt.rgba(1, 1, 1, 0.07)
    readonly property color quietButton: Qt.rgba(1, 1, 1, 0.13)
    readonly property int buttonHeight: 36
    readonly property int buttonMinWidth: 112
    readonly property int buttonPadding: 22
    readonly property color switchOff: Qt.rgba(1, 1, 1, 0.18)

    // The dots in the bar that show which step this is.
    readonly property int dotSize: 7
    readonly property color dot: Qt.rgba(1, 1, 1, 0.28)

    // The lines shown while installing: how long each stays and how long it takes to
    // give way to the next, in milliseconds.
    readonly property int slideStay: 9000
    readonly property int slideFade: 700

    // Motion, in milliseconds.
    readonly property int quick: 140
    readonly property int settle: 200
}
