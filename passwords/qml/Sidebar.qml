pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design
import WaveOSPasswords

// Passwords' sidebar: the design system's sidebar glass, the traffic lights laid over its
// top by the window, and the categories as tiles in two columns, each with its symbol on a
// coloured disc, its count and its name, the chosen one filled with the accent.
SidebarPanel {
    id: sidebar

    required property var host

    showsControls: false

    readonly property var tiles: [
        { id: "all", name: "All", symbol: "key", color: Tokens.colors.accent },
        { id: "codes", name: "Codes", symbol: "codes", color: Look.codesColor },
        { id: "wifi", name: "Wi-Fi", symbol: "wifi", color: Look.wifiColor },
        { id: "security", name: "Security", symbol: "check", color: Look.securityColor },
        { id: "deleted", name: "Deleted", symbol: "trash", color: Look.deletedColor }
    ]

    Item {
        width: parent.width
        height: sidebar.height - 2 * sidebar.look.margin

        Grid {
            // The glass starts at the kit's margin; the tiles where Passwords has them.
            x: Look.tilesX - sidebar.look.margin
            y: Look.tilesTop - sidebar.look.margin - sidebar.look.padding[0]
            columns: 2
            columnSpacing: Look.tileGapX
            rowSpacing: Look.tileGapY

            Repeater {
                model: sidebar.tiles

                Tile {
                    required property var modelData
                    name: modelData.name
                    symbol: Look.sym(modelData.symbol)
                    tint: modelData.color
                    count: sidebar.host.counts[modelData.id]
                    chosen: sidebar.host.category === modelData.id
                    onClicked: sidebar.host.choose(modelData.id)
                }
            }
        }
    }
}
