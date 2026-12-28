pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSConsole

// The list: for the device and system.log the messages (Type, Time, Process, Message, in a
// fixed-width face as Console sets them), every other row on a rounded grey band; for the
// reports each report (Process, Date, and the signal or size). A click chooses a row; the
// arrow keys move along; scrolling up from the end stops the list following new messages,
// and coming back to the end (or Now) starts it again.
FocusScope {
    id: table

    required property var host
    readonly property bool messages: host.messages
    readonly property var headings: messages ? ["Type", "Time", "Process", "Message"] : ["Process", "Date", host.view === "crash" ? "Signal" : "Size"]
    readonly property var columnX: messages ? Look.columnX : [Look.columnX[0], width * 0.45, width * 0.75]

    focus: true
    clip: true

    function choose(row) {
        if (!list || row < 0 || row >= list.count) {
            return;
        }
        host.selectedRow = row;
        list.positionViewAtIndex(row, ListView.Contain);
    }
    Keys.onUpPressed: if (list) choose(Math.max(0, host.selectedRow - 1))
    Keys.onDownPressed: if (list) choose(Math.min(list.count - 1, host.selectedRow + 1))

    Item {
        id: header
        width: parent.width
        height: Look.headerHeight

        Repeater {
            model: table.headings
            Item {
                id: heading
                required property string modelData
                required property int index
                x: table.columnX[index]
                height: parent.height
                Rectangle {
                    visible: heading.index > 0
                    x: -Look.columnLine
                    y: 6
                    width: 1
                    height: parent.height - 12
                    color: Tokens.colors.labelsQuaternary
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: heading.modelData
                    font.pixelSize: Look.fontSize
                    color: Tokens.colors.labelsPrimary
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

    // The messages and the reports each have a list of their own: one list given the other's
    // model, its rows still bound to the first, brought the window down.
    readonly property ListView list: (table.messages ? messagesList.item : reportsList.item) || null
    Loader {
        id: messagesList
        readonly property bool mode: true
        y: header.height
        width: parent.width
        height: parent.height - y
        active: table.messages
        sourceComponent: listComponent
    }
    Loader {
        id: reportsList
        readonly property bool mode: false
        y: header.height
        width: parent.width
        height: parent.height - y
        active: !table.messages
        sourceComponent: listComponent
    }

    Component {
        id: listComponent
        ListView {
            id: list
            // Fixed for this list's life: the messages, or the reports.
            readonly property bool messagesMode: parent ? parent.mode === true : true
            anchors.fill: parent
            clip: true
            model: messagesMode ? journal : table.host.reportList
            boundsBehavior: Flickable.StopAtBounds
            reuseItems: true
            T.ScrollBar.vertical: ScrollBar {}
            onMovementEnded: table.host.following = atYEnd
            onContentYChanged: if (moving && !atYEnd) table.host.following = false

            delegate: Item {
                id: row
                required property int index
                required property var model
                readonly property var entry: list.messagesMode ? model : model.modelData
                readonly property bool chosen: index === table.host.selectedRow
                readonly property bool active: Tokens.alwaysActive || Window.active
                readonly property color ink: chosen && active ? Tokens.colors.labelsWhite : Tokens.colors.labelsPrimary

                width: ListView.view.width
                height: Look.rowHeight

                Rectangle {
                    x: Look.rowInset
                    width: parent.width - Look.rowInset - Look.rowEnd
                    height: parent.height
                    radius: Look.rowRadius
                    visible: row.chosen || row.index % 2 === 1
                    color: row.chosen ? (row.active ? Tokens.colors.accent
                                                    : Qt.rgba(Tokens.colors.controlFill.r, Tokens.colors.controlFill.g, Tokens.colors.controlFill.b, 0.14))
                                      : Tokens.colors.fillsOpaqueQuaternary
                }

                // A message.
                Item {
                    anchors.fill: parent
                    visible: list.messagesMode
                    Rectangle {
                        x: Look.columnX[0] + 4
                        anchors.verticalCenter: parent.verticalCenter
                        width: 8
                        height: 8
                        radius: 4
                        visible: list.messagesMode && row.entry.type !== undefined && row.entry.type !== 2 && row.entry.type !== 3
                        color: row.entry.type === 0 ? Look.faultColor : row.entry.type === 1 ? Look.errorColor : Look.debugColor
                    }
                    Mono {
                        color: row.ink
                        x: Look.columnX[1] + Look.cellInset
                        width: Look.columnX[2] - x - 10
                        text: list.messagesMode ? row.entry.time || "" : ""
                    }
                    Mono {
                        color: row.ink
                        x: Look.columnX[2] + Look.cellInset
                        width: Look.columnX[3] - x - 8
                        text: list.messagesMode ? row.entry.process || "" : ""
                    }
                    Mono {
                        color: row.ink
                        x: Look.columnX[3] + Look.cellInset
                        width: parent.width - x - 14
                        text: list.messagesMode ? row.entry.message || "" : ""
                    }
                }
                // A report.
                Item {
                    anchors.fill: parent
                    visible: !list.messagesMode
                    Repeater {
                        model: list.messagesMode ? [] : [row.entry.process, row.entry.date, row.entry.kind]
                        Text {
                            required property string modelData
                            required property int index
                            x: table.columnX[index]
                            width: (index < 2 ? table.columnX[index + 1] : table.width) - x - 12
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData
                            elide: Text.ElideRight
                            font.pixelSize: WindowMetrics.body
                            color: row.ink
                        }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    onPressed: {
                        table.forceActiveFocus();
                        table.host.selectedRow = row.index;
                    }
                }
            }

            // What the list says while it is empty.
            Text {
                anchors.centerIn: parent
                width: parent.width - 40
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                visible: list.count === 0
                text: table.host.view === "device" ? (journal.streaming ? "Waiting for messages…" : "Click Start to begin streaming the messages of this computer.")
                    : table.host.view === "boot" ? (journal.loading ? "" : "No messages.")
                    : table.host.view === "crash" ? "No crash reports." : "No log reports."
                font.pixelSize: WindowMetrics.body
                color: Tokens.colors.labelsSecondary
            }
        }
    }

    component Mono: Text {
        anchors.verticalCenter: parent.verticalCenter
        elide: Text.ElideRight
        font.family: "monospace"
        font.pixelSize: Look.fontSize
    }
}
