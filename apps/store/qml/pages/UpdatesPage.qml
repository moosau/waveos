pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design
import WaveOSStore

// Updates, as WaveOS's Store has it: Update All at the right of the page's name,
// "Available", and the apps with an update in two columns, each its icon, name and date
// with Update at the right, and under them what the update says of itself with "more". The
// updates are the package manager's (apps of Ubuntu's catalogue, and the system's own
// packages as one row) and snapd's.
Page {
    id: page

    title: "Updates"

    readonly property var rows: store.updates
    readonly property real columnWidth: (bodyWidth - Look.columnGap) / 2

    // Update All, on the name's line.
    Text {
        parent: page.contentItem
        visible: page.rows.length > 0
        x: page.width - Look.pageMargin - width - Look.linkEnd
        y: Look.titleBaseline + Look.updateAllDrop - baselineOffset
        text: "Update All"
        color: Tokens.colors.accent
        font.pixelSize: Look.updateAllSize

        ActionArea {
            label: "Update All"
            onClicked: store.updateAll()
        }
    }

    Item {
        width: page.bodyWidth
        height: Look.availableBaseline + Look.updatesRowsGap
        visible: page.rows.length > 0

        Text {
            x: Look.textInset
            y: Look.availableBaseline - baselineOffset
            text: "Available"
            color: Tokens.colors.labelsPrimary
            font: Look.sectionTitleFont
        }
    }

    // Two columns, filled across and down; each row as tall as its notes make it.
    Row {
        spacing: Look.columnGap
        visible: page.rows.length > 0

        Repeater {
            model: 2

            Column {
                id: column
                required property int index
                width: page.columnWidth

                Repeater {
                    model: page.rows.filter((r, i) => i % 2 === column.index)

                    UpdateRow {
                        required property var modelData
                        required property int index
                        width: column.width
                        update: modelData
                        last: index === Math.ceil((page.rows.length - column.index) / 2) - 1
                    }
                }
            }
        }
    }

    // Nothing to update.
    Item {
        visible: page.rows.length === 0
        width: page.bodyWidth
        height: page.height - Look.titleBaseline - 2 * Look.pageMargin

        Text {
            anchors.centerIn: parent
            text: store.checkingUpdates ? "Checking for Updates…" : "Your apps are up to date."
            color: Tokens.colors.labelsSecondary
            font.pixelSize: Look.headerSummarySize
        }
    }

    // An app with an update: its icon, name and date, Update at the right, and its notes.
    component UpdateRow: Item {
        id: row
        required property var update
        property bool last: false

        // To the hairline under the notes and the room under it before the next row.
        height: notes.y + notes.height - 4 + Look.notesRule + 1 + Look.afterRule

        ActionArea {
            label: row.update.name || qsTr("Show update")
            enabled: row.update.kind !== "system"
            onClicked: page.host.openApp(row.update.key)
        }

        Item {
            width: Look.iconBox
            height: Look.iconBox

            AppIcon {
                anchors.centerIn: parent
                size: Look.iconSize
                source: row.update.icon || ""
            }
        }
        Text {
            x: Look.nameX
            y: Look.nameBaseline - baselineOffset
            width: button.x - x - 12
            text: row.update.name || ""
            elide: Text.ElideRight
            color: Tokens.colors.labelsPrimary
            font: Look.nameFont
        }
        Text {
            x: Look.nameX
            y: Look.dateBaseline - baselineOffset
            width: button.x - x - 12
            text: Look.when(row.update.date) || (row.update.version ? "Version " + row.update.version : "")
            elide: Text.ElideRight
            color: Tokens.colors.labelsSecondary
            font.pixelSize: Look.dateSize
            font.letterSpacing: Tokens.textSpacing(Look.dateSize)
        }
        GetButton {
            id: button
            appKey: row.update.key
            anchors.right: parent.right
            y: Look.buttonCentre - height / 2
        }
        MoreText {
            id: notes
            x: Look.textInset
            // The first line's baseline where the Store's is: a line's height is 18,
            // its baseline about 4 above its foot.
            y: Look.notesBaseline - Look.notesLine + 4
            width: parent.width - x - Look.textInset
            text: row.update.notes || ""
            lines: Look.notesLines
        }
        Hairline {
            visible: !row.last
            y: notes.y + notes.height - 4 + Look.notesRule
            width: parent.width
        }
    }
}
