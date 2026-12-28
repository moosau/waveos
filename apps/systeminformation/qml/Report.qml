pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSSystemInformation

// A part's report, as System Information sets it: an overview is its heading in bold and
// its lines of names and values, the values in a column of their own; a list (USB devices,
// applications, fonts) is a table, sorted by a click on a heading, and the chosen row's
// details under it, set as an overview's lines. Every value can be chosen and copied.
Item {
    id: view

    required property var host
    required property var report
    readonly property bool table: view.report.kind === "table"
    // The table's order: the column and which way.
    property int sortColumn: 0
    property bool ascending: true
    readonly property var sortedRows: {
        const rows = (view.report.rows || []).slice();
        const c = sortColumn;
        const way = ascending ? 1 : -1;
        rows.sort((a, b) => way * String(a.cells[c]).localeCompare(String(b.cells[c]), undefined, { numeric: true }));
        return rows;
    }
    onReportChanged: {
        sortColumn = 0;
        ascending = true;
        // The tables keep their own order (applications by name, installations newest
        // first) until a heading is clicked.
        sorted = false;
    }
    property bool sorted: false
    readonly property var rows: sorted ? sortedRows : (view.report.rows || [])

    // From the design: 11-point, the lines 13 apart, the values 143.5 past
    // the names.
    readonly property real fontSize: 11
    readonly property real lineHeight: 13

    // A table's columns share its width, the first (the names) more than the others.
    function columnWidth(index) {
        const count = Math.max(1, (view.report.columns || []).length);
        return (width / (count + 0.6)) * (index === 0 ? 1.6 : 1);
    }
    readonly property real valueX: 143.5

    // An overview.
    Flickable {
        anchors.fill: parent
        visible: !view.table
        contentHeight: overview.implicitHeight + 40
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        T.ScrollBar.vertical: ScrollBar {}

        Column {
            id: overview
            width: parent.width
            y: 10
            spacing: 14
            Repeater {
                model: view.report.sections || []
                Column {
                    id: section
                    required property var modelData
                    width: overview.width
                    spacing: 14
                    Text {
                        text: section.modelData.heading
                        font.pixelSize: view.fontSize
                        font.weight: Font.Bold
                        color: Tokens.colors.labelsPrimary
                    }
                    Pairs {
                        x: 6
                        width: parent.width - 6
                        pairs: section.modelData.pairs
                    }
                }
            }
            Text {
                width: parent.width
                visible: !!view.report.note
                text: view.report.note || ""
                wrapMode: Text.Wrap
                font.pixelSize: view.fontSize
                color: Tokens.colors.labelsSecondary
            }
        }
    }

    // A table, and the chosen row's details under it.
    Item {
        anchors.fill: parent
        visible: view.table

        Item {
            id: tableArea
            y: 10
            width: parent.width
            height: view.rows.length === 0 ? 40 : Math.max(120, (parent.height - y) * 0.48)

            Row {
                id: headings
                width: parent.width
                height: 24
                Repeater {
                    model: view.report.columns || []
                    T.AbstractButton {
                        id: heading
                        required property string modelData
                        required property int index
                        width: view.columnWidth(index)
                        height: parent.height
                        onClicked: {
                            if (view.sorted && view.sortColumn === index) {
                                view.ascending = !view.ascending;
                            } else {
                                view.sortColumn = index;
                                view.ascending = true;
                            }
                            view.sorted = true;
                        }
                        Rectangle {
                            visible: heading.index > 0
                            y: 5
                            width: 1
                            height: parent.height - 10
                            color: Tokens.colors.labelsQuaternary
                        }
                        Text {
                            x: 8
                            anchors.verticalCenter: parent.verticalCenter
                            text: heading.modelData
                            font.pixelSize: view.fontSize
                            font.weight: view.sorted && view.sortColumn === heading.index ? Font.Bold : Font.Medium
                            color: Tokens.colors.labelsPrimary
                        }
                        Glyph {
                            visible: view.sorted && view.sortColumn === heading.index
                            anchors.right: parent.right
                            anchors.rightMargin: 6
                            anchors.verticalCenter: parent.verticalCenter
                            width: 8
                            height: 8
                            kind: view.ascending ? "chevronUp" : "chevronDown"
                            size: 8
                            weight: Font.DemiBold
                            color: Tokens.colors.labelsSecondary
                        }
                    }
                }
            }
            Rectangle {
                y: headings.height
                width: parent.width
                height: 1
                color: Tokens.colors.labelsQuaternary
            }
            ListView {
                id: list
                y: headings.height + 2
                width: parent.width
                height: parent.height - y
                clip: true
                model: view.rows
                boundsBehavior: Flickable.StopAtBounds
                reuseItems: true
                focus: true
                T.ScrollBar.vertical: ScrollBar {}
                Keys.onUpPressed: view.host.chosenRow = Math.max(0, view.host.chosenRow - 1)
                Keys.onDownPressed: view.host.chosenRow = Math.min(count - 1, view.host.chosenRow + 1)
                delegate: Rectangle {
                    id: tableRow
                    required property var modelData
                    required property int index
                    readonly property bool chosen: index === view.host.chosenRow
                    readonly property bool active: Tokens.alwaysActive || Window.active
                    width: ListView.view.width
                    height: 19
                    radius: 5
                    color: chosen ? (active ? Tokens.colors.accent : Qt.rgba(Tokens.colors.controlFill.r, Tokens.colors.controlFill.g, Tokens.colors.controlFill.b, 0.14))
                         : index % 2 === 1 ? Tokens.colors.fillsOpaqueQuaternary : "transparent"
                    Row {
                        height: parent.height
                        Repeater {
                            model: tableRow.modelData.cells
                            Text {
                                required property string modelData
                                required property int index
                                width: view.columnWidth(index)
                                leftPadding: 8
                                rightPadding: 6
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData
                                elide: Text.ElideRight
                                font.pixelSize: view.fontSize
                                color: tableRow.chosen && tableRow.active ? Tokens.colors.labelsWhite : Tokens.colors.labelsPrimary
                            }
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        onPressed: {
                            view.host.chosenRow = tableRow.index;
                            list.forceActiveFocus();
                        }
                    }
                }
                onCountChanged: if (count > 0 && view.host.chosenRow < 0) view.host.chosenRow = 0
            }
        }
        Rectangle {
            id: split
            y: tableArea.y + tableArea.height + 4
            width: parent.width
            height: 1
            color: Tokens.colors.labelsQuaternary
            visible: view.rows.length > 0
        }
        Flickable {
            y: split.y + 10
            width: parent.width
            height: parent.height - y
            contentHeight: details.implicitHeight + 20
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            T.ScrollBar.vertical: ScrollBar {}
            Column {
                id: details
                width: parent.width
                spacing: 10
                readonly property var chosen: view.host.chosenRow >= 0 && view.host.chosenRow < view.rows.length
                                              ? view.rows[view.host.chosenRow] : null
                Text {
                    visible: details.chosen !== null
                    text: details.chosen ? details.chosen.cells[0] + ":" : ""
                    font.pixelSize: view.fontSize
                    font.weight: Font.Bold
                    color: Tokens.colors.labelsPrimary
                }
                Pairs {
                    x: 6
                    width: parent.width - 6
                    pairs: details.chosen ? details.chosen.details : []
                }
                Text {
                    width: parent.width
                    visible: !!view.report.note
                    text: view.report.note || ""
                    wrapMode: Text.Wrap
                    font.pixelSize: view.fontSize
                    color: Tokens.colors.labelsSecondary
                }
            }
        }
    }

    // Names and their values.
    component Pairs: Column {
        id: pairs
        property var pairs: []
        Repeater {
            model: pairs.pairs
            Item {
                id: pair
                required property var modelData
                width: pairs.width
                height: value.lineCount > 1 ? value.implicitHeight : view.lineHeight
                Text {
                    width: view.valueX - 4
                    text: pair.modelData[0] + ":"
                    elide: Text.ElideRight
                    font.pixelSize: view.fontSize
                    color: Tokens.colors.labelsPrimary
                }
                TextEdit {
                    id: value
                    x: view.valueX
                    width: parent.width - x
                    text: pair.modelData[1]
                    readOnly: true
                    selectByMouse: true
                    wrapMode: TextEdit.Wrap
                    font.pixelSize: view.fontSize
                    color: Tokens.colors.labelsPrimary
                    selectionColor: Tokens.colors.accent
                    selectedTextColor: Tokens.colors.labelsWhite
                }
            }
        }
    }
}
