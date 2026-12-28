pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design
import WaveOSStore

// Categories, as WaveOS's Store has it: the categories in three columns, each a
// coloured symbol and a name over a hairline, and under them a list of apps. A category
// pressed lists its apps. The categories are the desktop standard's, under WaveOS's names
// (Picks.categories).
Page {
    id: page

    title: "Categories"
    loaded: store.ready

    readonly property real columnWidth: (bodyWidth - 2 * Look.columnGap) / 3
    readonly property int rows: Math.ceil(Picks.categories.length / 3)

    Item {
        width: page.bodyWidth
        height: Look.categoriesTop + page.rows * Look.categoryRow

        Repeater {
            model: Picks.categories

            Item {
                id: cell
                required property var modelData
                required property int index
                // Across each row, then down (Business, Developer Tools, Education;
                // Entertainment, Finance, Games).
                readonly property int column: index % 3
                readonly property int row: Math.floor(index / 3)
                x: column * (page.columnWidth + Look.columnGap)
                y: Look.categoriesTop + row * Look.categoryRow
                width: page.columnWidth
                height: Look.categoryRow

                // In its own colours, not tinted: as WaveOS's, each category's symbol is a
                // small coloured picture.
                Image {
                    x: Look.categorySymbolX - width / 2
                    y: Look.categorySymbolY - height / 2
                    width: Look.categorySymbol
                    height: Look.categorySymbol
                    sourceSize: Qt.size(2 * width, 2 * height)
                    source: Look.sym(cell.modelData.symbol)
                }
                Text {
                    x: Look.categoryTextX
                    y: Look.categoryBaseline - baselineOffset
                    width: parent.width - x
                    text: cell.modelData.title
                    elide: Text.ElideRight
                    color: Tokens.colors.labelsPrimary
                    font.pixelSize: Look.categorySize
                }
                Hairline {
                    x: Look.categoryRuleX
                    y: parent.height - 1
                    width: parent.width - x
                }
                ActionArea {
                    label: cell.modelData.title
                    onClicked: page.host.openList(cell.modelData.title, { categories: cell.modelData.categories })
                }
            }
        }
    }

    Item { width: 1; height: Look.afterCategories }

    Section {
        width: page.bodyWidth
        title: Picks.essentials.title
    }
    AppGrid {
        width: page.bodyWidth
        apps: store.ready ? store.apps(Picks.essentials.packages) : []
        onChosen: (key) => page.host.openApp(key)
    }
}
