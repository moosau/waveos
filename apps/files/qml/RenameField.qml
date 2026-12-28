import QtQuick
import WaveOS.Design
import WaveOSFiles

// Editing an item's name in place: the name in a field with the accent's ring, all of it
// but its extension selected. Return or a click elsewhere keeps the new name; Escape
// leaves the old one.
Rectangle {
    id: field

    // The name as it is, and whether the item is a folder (no extension to leave out).
    required property string name
    property bool isDir: false
    property bool centred: false
    property real pixelSize: 13
    property real maxWidth: 240
    property real minWidth: 40

    signal accepted(string value)
    signal canceled()

    property bool done: false

    function finish(keep) {
        if (done)
            return;
        done = true;
        if (keep && input.text.trim() !== "" && input.text !== name)
            accepted(input.text);
        else
            canceled();
    }

    implicitWidth: Math.min(maxWidth, Math.max(minWidth, input.contentWidth + 16))
    implicitHeight: input.contentHeight + 4
    radius: 3
    color: Tokens.dark ? Tokens.colors.windowBackground : "white"
    border.width: 1
    border.color: Qt.rgba(Tokens.colors.accent.r, Tokens.colors.accent.g, Tokens.colors.accent.b, 0.9)

    // A soft ring of the accent round it, as Files's name field has (thinner than a
    // control's focus ring).
    Rectangle {
        anchors.fill: parent
        anchors.margins: -2
        radius: parent.radius + 2
        color: "transparent"
        border.width: 2
        border.color: Qt.rgba(Tokens.colors.accent.r, Tokens.colors.accent.g, Tokens.colors.accent.b, Tokens.focusRingOpacity)
    }

    TextInput {
        id: input
        Accessible.role: Accessible.EditableText
        Accessible.editable: true
        Accessible.readOnly: false
        Accessible.name: qsTr("Rename %1").arg(field.name)
        anchors.fill: parent
        anchors.leftMargin: 5
        anchors.rightMargin: 5
        verticalAlignment: TextInput.AlignVCenter
        horizontalAlignment: field.centred ? TextInput.AlignHCenter : TextInput.AlignLeft
        text: field.name
        font.pixelSize: field.pixelSize
        color: Tokens.colors.labelsPrimary
        selectionColor: Qt.rgba(Tokens.colors.accent.r, Tokens.colors.accent.g, Tokens.colors.accent.b, 0.35)
        selectedTextColor: Tokens.colors.labelsPrimary
        selectByMouse: true
        clip: true
        focus: true

        Component.onCompleted: {
            forceActiveFocus();
            const dot = field.isDir ? -1 : text.lastIndexOf(".");
            select(0, dot > 0 ? dot : text.length);
        }
        Keys.onReturnPressed: (event) => { field.finish(true); event.accepted = true; }
        Keys.onEnterPressed: (event) => { field.finish(true); event.accepted = true; }
        Keys.onEscapePressed: (event) => { field.finish(false); event.accepted = true; }
        // Tab keeps the name.
        Keys.onTabPressed: (event) => { field.finish(true); event.accepted = true; }
        onActiveFocusChanged: if (!activeFocus) field.finish(true)
    }
}
