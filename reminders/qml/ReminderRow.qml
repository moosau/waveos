import QtQuick
import WaveOS.Design
import WaveOSReminders

// A reminder: the circle that marks it done (a ring of
// grey; done, a disc of its list's colour with a ring round it), its priority's marks and
// its title (typed over where it is), its notes, its date (red once past) and, in a
// smart list, the list it is in; its flag at the right, and, while the pointer is over it
// or it is chosen, the button that opens its inspector. A subtask is set in under its
// reminder.
Item {
    id: row

    required property var host
    required property var reminder
    property int level: 0
    property bool selected: false
    property bool showList: false

    readonly property color color: reminder.color || "#007aff"
    readonly property bool overdue: host.hasDate(reminder) && !reminder.completed
                                    && (reminder.dueAllDay ? reminder.due < new Date(new Date().getFullYear(), new Date().getMonth(), new Date().getDate())
                                                           : reminder.due < new Date())
    readonly property string marks: reminder.priority >= 1 && reminder.priority <= 4 ? "!!! "
                                  : reminder.priority === 5 ? "!! " : reminder.priority >= 6 ? "! " : ""
    readonly property string dateText: {
        if (!host.hasDate(reminder))
            return "";
        const d = reminder.due;
        const today = new Date();
        const start = new Date(today.getFullYear(), today.getMonth(), today.getDate());
        const days = Math.round((new Date(d.getFullYear(), d.getMonth(), d.getDate()) - start) / 86400000);
        const day = days === 0 ? "Today" : days === 1 ? "Tomorrow" : days === -1 ? "Yesterday"
                  : days > 0 && days < 7 ? d.toLocaleDateString(Qt.locale(), "dddd") : d.toLocaleDateString(Qt.locale(), Locale.ShortFormat);
        return reminder.dueAllDay ? day : day + ", " + d.toLocaleTimeString(Qt.locale(), Locale.ShortFormat);
    }
    readonly property string detail: [dateText, showList ? reminder.listName : "", reminder.repeat ? "Repeats" : ""].filter(s => s).join("  ·  ")

    readonly property real indent: level * 28

    height: Math.max(Look.rowHeight, column.height + 2 * Look.rowPadding)

    Rectangle {
        anchors.fill: parent
        visible: row.selected
        color: Tokens.dark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.05)
    }

    MouseArea {
        id: hover
        anchors.fill: parent
        hoverEnabled: true
        onClicked: {
            row.host.selectedUid = row.reminder.uid;
            title.forceActiveFocus();
        }
        onDoubleClicked: row.host.inspect(row.reminder, info)
    }

    // The circle.
    Item {
        x: Look.circleCentre + row.indent - width / 2
        y: (Look.rowHeight - height) / 2
        width: Look.circle + 6
        height: Look.circle + 6
        Rectangle {
            anchors.centerIn: parent
            width: Look.circle
            height: Look.circle
            radius: width / 2
            color: "transparent"
            border.width: 1.2
            border.color: row.reminder.completed ? row.color : Tokens.colors.labelsTertiary
        }
        Rectangle {
            anchors.centerIn: parent
            visible: row.reminder.completed
            width: Look.circle - 5
            height: width
            radius: width / 2
            color: row.color
        }
        MouseArea {
            anchors.fill: parent
            onClicked: row.host.toggleDone(row.reminder)
        }
    }

    Column {
        id: column
        x: Look.textX + row.indent
        y: Look.rowPadding
        width: parent.width - x - 56
        spacing: 1

        Row {
            width: parent.width
            Text {
                visible: row.marks !== ""
                text: row.marks
                color: row.color
                font.pixelSize: Look.reminderSize
                font.weight: Font.Bold
            }
            TextInput {
                id: title
                width: parent.width - (row.marks !== "" ? 30 : 0)
                text: row.reminder.title
                Accessible.role: Accessible.EditableText
                Accessible.name: text
                color: row.reminder.completed ? Tokens.colors.labelsSecondary : Tokens.colors.labelsPrimary
                selectionColor: Tokens.colors.accent
                font.pixelSize: Look.reminderSize
                clip: true
                readOnly: row.reminder.completed
                function commit() {
                    if (text !== row.reminder.title && text.trim() !== "")
                        row.host.update(row.reminder, { title: text });
                    else if (text.trim() === "")
                        text = row.reminder.title;
                }
                onActiveFocusChanged: {
                    if (activeFocus)
                        row.host.selectedUid = row.reminder.uid;
                    else
                        commit();
                }
                Keys.onReturnPressed: {
                    commit();
                    focus = false;
                    row.host.newReminder();
                }
                Keys.onEscapePressed: {
                    text = row.reminder.title;
                    focus = false;
                }
            }
        }
        Text {
            visible: row.reminder.notes !== ""
            width: parent.width
            elide: Text.ElideRight
            maximumLineCount: 2
            wrapMode: Text.Wrap
            text: row.reminder.notes
            color: Tokens.colors.labelsSecondary
            font.pixelSize: Look.noteSize
        }
        Text {
            visible: row.detail !== ""
            width: parent.width
            elide: Text.ElideRight
            text: row.detail
            color: row.overdue ? "#ff3b30" : Tokens.colors.labelsSecondary
            font.pixelSize: Look.noteSize
        }
        Text {
            visible: row.reminder.subtasks > 0 && row.level === 0
            text: row.reminder.subtasks === 1 ? "1 subtask" : row.reminder.subtasks + " subtasks"
            color: Tokens.colors.labelsSecondary
            font.pixelSize: Look.noteSize
        }
    }

    Row {
        anchors.right: parent.right
        anchors.rightMargin: Look.infoEnd
        y: (Look.rowHeight - height) / 2
        spacing: 8
        SymbolIcon {
            visible: row.reminder.flagged
            size: 15
            source: Look.sym("flag")
            color: Look.flagged
        }
        Item {
            id: info
            width: Look.infoSize
            height: Look.infoSize
            visible: hover.containsMouse || row.selected || infoPress.containsMouse
            // An i in a ring.
            Glyph {
                anchors.fill: parent
                name: "info"
                weight: Font.Normal
                color: Tokens.colors.accent
            }
            MouseArea {
                id: infoPress
                anchors.fill: parent
                anchors.margins: -4
                hoverEnabled: true
                onClicked: row.host.inspect(row.reminder, info)
            }
        }
    }
}
