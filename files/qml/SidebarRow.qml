import QtQuick
import WaveOS.Design
import WaveOSFiles

// A place in Files's sidebar: the design system's SidebarItem (its height, insets and
// corners), laid out as Files lays its rows: a 20-point symbol with its middle 29 in, the
// name 46 in, 32 tall, the name in the regular weight. The chosen place is on a faint grey
// pill with its symbol and name in the accent; in a window not in use the others go grey
// and the pill fainter, as WaveOS's Files has them. Files dropped on it go there. A disk
// that can be ejected has its eject button at the end. At Settings > Appearance's other
// sidebar sizes the row is the kit's height for it and the symbol 16 or 24, on the same middle.
SidebarItem {
    id: row

    required property var host
    property string label: ""
    property string url: ""
    property string symbol: ""
    // A tag's colour (a palette name), drawn as a dot where the symbol would be.
    property string tagColor: ""
    property bool ejectable: false
    property bool acceptsDrops: url.startsWith("file:") || url.startsWith("trash:")

    signal ejectClicked()

    readonly property bool current: host.currentUrl.replace(/\/$/, "") === url.replace(/\/$/, "")
    readonly property color accent: Tokens.colors.accentLabel
    // Files's greys (Look): the names and symbols near black in a window in use, half
    // grey in one not in use; the chosen place's in the accent, paler not in use.
    readonly property color labelColor: current ? (windowActive ? accent : Qt.rgba(accent.r, accent.g, accent.b, 0.7))
                                      : Look.ink(windowActive ? Look.sidebarInk : Look.sidebarInkInactive)
    // The symbols lighter than the names: WaveOS draws them with strokes of 1.4 at 2x,
    // where a whole pixel of WaveOS's 1x screen in the names' grey reads near black; they
    // are drawn thinner (Look.sidebarSymbolInk) and a shade paler.
    readonly property color symbolColor: current ? labelColor
                                       : Look.ink(windowActive ? Look.sidebarSymbolInk : Look.sidebarSymbolInkInactive)
    // The symbol's size at the sidebar's size, and how much it is past the medium one's.
    symbolSize: kitSize === "small" ? 16 : kitSize === "large" ? 24 : Look.sidebarSymbolSize
    readonly property real grown: symbolSize - Look.sidebarSymbolSize

    height: kitSize === "medium" ? Look.sidebarRowHeight : look.height
    highlighted: current || drop.containsDrag
    text: ""
    icon.source: ""

    Image {
        visible: row.symbol !== ""
        x: Look.sidebarSymbolX - row.grown / 2
        anchors.verticalCenter: parent.verticalCenter
        width: row.symbolSize
        height: row.symbolSize
        sourceSize: Qt.size(2 * width, 2 * height)
        source: row.symbol ? Look.sym(row.symbol, row.symbolColor) : ""
    }
    Rectangle {
        visible: row.tagColor !== ""
        x: Look.sidebarSymbolX + 3
        anchors.verticalCenter: parent.verticalCenter
        width: 11
        height: 11
        radius: 5.5
        color: row.tagColor ? Tokens.colors[row.tagColor] : "transparent"
    }
    Text {
        x: Look.sidebarTextX + row.grown / 2
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width - x - row.look.inset - 8 - (row.ejectable ? 20 : 0)
        text: row.label
        elide: Text.ElideRight
        font.pixelSize: row.look.font.size
        font.weight: Tokens.textWeight(row.look.font.size, row.look.font.weight)
        font.letterSpacing: Tokens.textSpacing(row.look.font.size)
        color: row.labelColor
    }

    // Eject, at the end of a disk's row.
    MouseArea {
        visible: row.ejectable
        anchors.right: parent.right
        anchors.rightMargin: row.look.inset + 6
        anchors.verticalCenter: parent.verticalCenter
        width: 18
        height: 18
        onClicked: row.ejectClicked()

        Image {
            anchors.centerIn: parent
            width: 14
            height: 14
            sourceSize: Qt.size(28, 28)
            source: Look.sym("eject", Tokens.colors.labelsSecondary)
        }
    }

    DropArea {
        id: drop
        anchors.fill: parent
        enabled: row.acceptsDrops
        onEntered: (drag) => {
            if (!drag.hasUrls)
                drag.accepted = false;
        }
        onDropped: (drop) => {
            const urls = drop.urls.map(u => u.toString());
            FileOps.drop(urls, row.url, drop.proposedAction === Qt.LinkAction ? 3 : 0);
            drop.accept(Qt.CopyAction);
        }
    }
}
