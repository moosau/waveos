import QtQuick
import WaveOSStore

// Apps in two columns of rows, filled across and then down, as the Store's lists are;
// the last row in each column has no hairline under it. Large: Develop's rows, the icon
// large and Get under the name (AppRowLarge).
Item {
    id: grid

    property var apps: []
    property bool large: false
    readonly property real pitch: large ? Look.largePitch : Look.rowPitch
    readonly property real columnWidth: (width - Look.columnGap) / 2
    readonly property int rows: Math.ceil(apps.length / 2)

    signal chosen(string key)

    implicitHeight: rows * pitch

    Repeater {
        model: grid.large ? grid.apps : []

        AppRowLarge {
            required property var modelData
            required property int index
            app: modelData
            x: (index % 2) * (grid.columnWidth + Look.columnGap)
            y: Math.floor(index / 2) * grid.pitch
            width: grid.columnWidth
            rule: Math.floor(index / 2) < grid.rows - 1
            onChosen: (key) => grid.chosen(key)
        }
    }
    Repeater {
        model: grid.large ? [] : grid.apps

        AppRow {
            required property var modelData
            required property int index
            app: modelData
            x: (index % 2) * (grid.columnWidth + Look.columnGap)
            y: Math.floor(index / 2) * grid.pitch
            width: grid.columnWidth
            rule: Math.floor(index / 2) < grid.rows - 1
            onChosen: (key) => grid.chosen(key)
        }
    }
}
