import QtQuick
import WaveOS.Design as D
import WaveOSShell

// A row of words in the Wi-Fi or Battery menu that is not an entry to choose: the menu's
// name in bold at the top, with a switch or a figure at its end ("Wi-Fi" and its switch,
// "Battery" and how full it is); the name over a group ("Known Networks"); or a line of
// plain information ("Power Source: Battery"). Set as the design sets them (Look.statusMenu…).
Item {
    id: row

    // "title", "heading", "subtitle" (the line under the title) or "note".
    property string kind: "note"
    property string text: ""
    // Words at the end of the row, in the secondary colour ("93%").
    property string detail: ""
    // A switch at the end of the row, and whether it is on.
    property bool hasSwitch: false
    property bool on: false
    // Not set, the row is left out of its menu and takes no room in it.
    property bool present: true
    signal flipped

    readonly property bool title: kind === "title"
    readonly property real textBaseline: title ? Look.statusMenuTitleBaseline
        : kind === "subtitle" ? Look.statusMenuSubtitleBaseline : Look.statusMenuHeadingBaseline
    // The menu's ink: an entry's name is black at 0.85 (D.MenuItem's inks), the rest the
    // secondary label colour.
    readonly property color primary: D.Tokens.dark ? Qt.rgba(1, 1, 1, 0.85) : Qt.rgba(0, 0, 0, 0.85)
    readonly property color secondary: D.Tokens.colors.labelsVibrantSecondaryAlpha
    readonly property real inset: Look.statusMenuInset - D.Tokens.menuLooks.padding[3]

    visible: present
    height: present ? implicitHeight : 0
    implicitHeight: title ? Look.statusMenuTitleHeight
        : kind === "subtitle" ? Look.statusMenuSubtitleHeight : Look.statusMenuHeadingHeight
    implicitWidth: Look.statusMenuWidth - D.Tokens.menuLooks.padding[1] - D.Tokens.menuLooks.padding[3]

    Text {
        id: words
        x: row.inset
        y: row.textBaseline - baselineOffset
        width: Math.min(implicitWidth, row.width - 2 * row.inset - (row.hasSwitch ? toggle.width + 8 : 0))
        text: row.text
        elide: Text.ElideRight
        textFormat: Text.PlainText
        color: row.title ? (row.enabled ? row.primary : D.Tokens.colors.labelsVibrantTertiaryAlpha) : row.secondary
        font.pixelSize: row.title ? D.Tokens.headlineRegular.pixelSize : Look.statusMenuNoteSize
        font.weight: row.title ? Font.Bold : row.kind === "heading" ? Font.DemiBold : Font.Normal
    }
    Text {
        visible: row.detail.length > 0
        anchors.right: parent.right
        anchors.rightMargin: row.inset
        y: row.textBaseline - baselineOffset
        text: row.detail
        textFormat: Text.PlainText
        color: row.secondary
        font.pixelSize: D.Tokens.headlineRegular.pixelSize
    }
    D.Switch {
        id: toggle
        visible: row.hasSwitch
        anchors.right: parent.right
        anchors.rightMargin: row.inset
        y: row.textBaseline - Look.statusMenuSwitchRise - height / 2
        controlSize: D.Design.Medium
        windowActive: true
        checked: row.on
        // The machine says what it is: the switch goes back to following it.
        onToggled: {
            row.flipped();
            toggle.checked = Qt.binding(() => row.on);
        }
    }
}
