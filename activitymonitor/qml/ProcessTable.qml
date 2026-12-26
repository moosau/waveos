pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSActivityMonitor

// The table of processes: the column headings (a click sorts by that column, again turns
// the order round), and a row for each process, every other one grey, the app's icon
// before an app's name. A click chooses a row (the accent behind it, grey while the window
// is not in use), a double click inspects it, the arrow keys move along, and a right click
// has the process's commands.
FocusScope {
    id: table

    required property var host
    readonly property int count: list.count
    readonly property var columns: host.columns
    // The name's column takes what the others leave.
    readonly property real fixedWidth: columns.reduce((sum, c) => sum + c.width, 0)
    readonly property real nameWidth: Math.max(160, width - fixedWidth)

    focus: true
    clip: true

    function choose(row) {
        if (row < 0 || row >= list.count) {
            return;
        }
        const item = list.itemAtIndex(row);
        list.positionViewAtIndex(row, ListView.Contain);
        table.host.selectedPid = monitorRow(row).pid;
    }
    function monitorRow(row) {
        const index = monitor.index(row, 0);
        return { pid: monitor.data(index, 259) };
    }

    Keys.onUpPressed: choose(Math.max(0, host.selectedRow - 1))
    Keys.onDownPressed: choose(Math.min(list.count - 1, host.selectedRow + 1))
    Keys.onReturnPressed: host.inspectSelected()
    Keys.onDeletePressed: host.quitSelected()

    // The headings.
    Item {
        id: header
        width: parent.width
        height: Look.headerHeight
        z: 1

        Rectangle {
            anchors.fill: parent
            color: Tokens.colors.windowBackground
        }
        Row {
            height: parent.height
            Heading {
                width: table.nameWidth
                key: "name"
                text: "Process Name"
                first: true
            }
            Repeater {
                model: table.columns
                Heading {
                    required property var modelData
                    width: modelData.width
                    key: modelData.key
                    text: modelData.title
                    alignRight: modelData.kind !== "text" && modelData.kind !== "yesno"
                }
            }
        }
        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: 1
            color: Tokens.colors.labelsQuaternary
        }
    }

    ListView {
        id: list
        y: header.height
        width: parent.width
        height: parent.height - y
        // The room over the first row is part of the list, so that it is there whenever the
        // list is put back at its top; a margin was scrolled past.
        header: Item {
            width: 1
            height: Look.rowsTop
        }
        footer: Item {
            width: 1
            height: Look.rowsTop
        }
        model: monitor
        boundsBehavior: Flickable.StopAtBounds
        reuseItems: true
        T.ScrollBar.vertical: ScrollBar {}

        delegate: Item {
            id: row
            required property int index
            required property string name
            required property string icon
            required property int pid
            required property int depth
            required property var model

            readonly property bool chosen: pid === table.host.selectedPid
            readonly property bool active: Tokens.alwaysActive || Window.active
            readonly property color textColor: chosen && active ? Tokens.colors.labelsWhite : Tokens.colors.labelsPrimary

            width: ListView.view.width
            height: Look.rowHeight

            Rectangle {
                anchors.fill: parent
                visible: row.index % 2 === 1 && !row.chosen
                color: Tokens.colors.fillsOpaqueQuaternary
            }
            Rectangle {
                anchors.fill: parent
                visible: row.chosen
                color: row.active ? Tokens.colors.accent : Qt.rgba(Tokens.colors.controlFill.r, Tokens.colors.controlFill.g,
                                                                   Tokens.colors.controlFill.b, 0.14)
            }

            Item {
                x: row.depth * Look.indent
                width: table.nameWidth - x
                height: parent.height
                Image {
                    x: Look.iconX
                    anchors.verticalCenter: parent.verticalCenter
                    width: Look.iconSize
                    height: Look.iconSize
                    visible: row.icon !== ""
                    source: row.icon !== "" ? "image://icon/" + row.icon : ""
                    sourceSize: Qt.size(32, 32)
                    asynchronous: true
                }
                Text {
                    x: Look.nameX
                    width: parent.width - x - 6
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.name
                    elide: Text.ElideRight
                    font.pixelSize: Look.fontSize
                    color: row.textColor
                }
            }
            Row {
                x: table.nameWidth
                height: parent.height
                Repeater {
                    model: table.columns
                    Text {
                        required property var modelData
                        readonly property bool numeric: modelData.kind !== "text" && modelData.kind !== "yesno"
                        width: modelData.width
                        anchors.verticalCenter: parent.verticalCenter
                        leftPadding: numeric ? 0 : Look.cellPadding
                        rightPadding: Look.cellPadding
                        horizontalAlignment: numeric ? Text.AlignRight : Text.AlignLeft
                        text: table.host.format(modelData.kind, row.model[modelData.key])
                        elide: Text.ElideRight
                        font.pixelSize: Look.fontSize
                        font.features: { "tnum": 1 }
                        color: row.textColor
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onPressed: mouse => {
                    table.forceActiveFocus();
                    table.host.selectedPid = row.pid;
                    if (mouse.button === Qt.RightButton) {
                        rowMenu.popup();
                    }
                }
                onDoubleClicked: table.host.inspectSelected()
            }
        }
    }

    // Sorted again or another list chosen, the table starts at its top.
    Connections {
        target: monitor
        function onSortChanged() { list.positionViewAtBeginning(); }
        function onFilterChanged() { list.positionViewAtBeginning(); }
        function onSearchChanged() { list.positionViewAtBeginning(); }
    }
    Timer {
        // Once the first looks have filled it.
        running: true
        interval: 1500
        onTriggered: list.positionViewAtBeginning()
    }

    // Empty room under the rows: a click there chooses nothing.
    MouseArea {
        anchors.fill: list
        z: -1
        onPressed: {
            table.forceActiveFocus();
            table.host.selectedPid = -1;
        }
    }

    Menu {
        id: rowMenu
        popupType: T.Popup.Window
        MenuItem { text: "Inspect Process"; onTriggered: table.host.inspectSelected() }
        MenuItem { text: "Quit Process"; enabled: table.host.canQuit; onTriggered: table.host.quitSelected() }
        MenuItem { text: "Send Signal to Process…"; enabled: table.host.canQuit; onTriggered: table.host.signalDialog.open() }
    }

    // A column's heading, as Activity Monitor's: its name in the label's colour, a hairline
    // before it, and, while the table is sorted by it, the order's chevron at its end.
    component Heading: T.AbstractButton {
        id: heading
        property string key
        property bool first: false
        property bool alignRight: false
        readonly property bool sorted: monitor.sortKey === key

        height: parent ? parent.height : Look.headerHeight
        focusPolicy: Qt.NoFocus
        onClicked: table.host.sortBy(key)

        Rectangle {
            visible: !heading.first
            x: 0
            y: 6
            width: 1
            height: parent.height - 12
            color: Tokens.colors.labelsQuaternary
        }
        Text {
            id: label
            x: heading.first ? Look.headingX : heading.alignRight ? parent.width - width - (heading.sorted ? Look.sortedHeadingEnd : Look.headingEnd)
                                                                 : Look.cellPadding
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, parent.width - Look.cellPadding - 14)
            text: heading.text
            elide: Text.ElideRight
            font.pixelSize: Look.fontSize
            font.weight: heading.sorted ? Font.DemiBold : Font.Normal
            color: Tokens.colors.labelsPrimary
        }
        Glyph {
            visible: heading.sorted
            x: heading.alignRight ? parent.width - Look.chevronEnd - width : label.x + label.width + 6
            anchors.verticalCenter: parent.verticalCenter
            width: 7
            height: 9
            kind: monitor.sortDescending ? "chevronDown" : "chevronUp"
            size: 9
            weight: Font.DemiBold
            color: Tokens.colors.labelsSecondary
        }
    }
}
