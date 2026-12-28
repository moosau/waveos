import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSPasswords

// A row of an entry's card: its label at the left and its value at the right in grey, a
// hairline under it. A click copies the value (it says Copied a moment); a password shows
// as dots until the pointer is over it, as Passwords shows it. While the entry is edited
// the value is a field.
Item {
    id: row

    property string label
    property string value
    property string placeholder
    property bool secret: false
    property bool editing: false
    property bool copyable: true
    property bool last: false
    property bool monospace: secret
    // The field's text while editing.
    property alias text: field.text
    // Something of its own at the right instead of the value (a code, a button).
    default property alias accessory: extra.data

    readonly property bool hasAccessory: extra.children.length > 0
    property bool copied: false

    implicitHeight: Look.detailRowHeight

    function startEditing() {
        field.text = value;
    }

    Text {
        id: name
        x: Look.detailInsetLeft
        anchors.verticalCenter: parent.verticalCenter
        text: row.label
        color: row.value === "" && !row.editing && !row.hasAccessory ? Tokens.colors.labelsSecondary : Tokens.colors.labelsPrimary
        font.pixelSize: WindowMetrics.body
    }

    HoverHandler {
        id: hover
        enabled: !row.editing && row.value !== ""
        cursorShape: row.copyable ? Qt.PointingHandCursor : Qt.ArrowCursor
    }
    TapHandler {
        enabled: !row.editing && row.copyable && row.value !== ""
        onTapped: {
            Keyring.copy(row.value);
            row.copied = true;
            copiedTimer.restart();
        }
    }
    Timer {
        id: copiedTimer
        interval: 1200
        onTriggered: row.copied = false
    }

    Text {
        id: shownValue
        visible: !row.editing && !row.hasAccessory
        anchors.right: parent.right
        anchors.rightMargin: Look.detailInsetRight
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(implicitWidth, parent.width - name.implicitWidth - 40)
        elide: Text.ElideMiddle
        horizontalAlignment: Text.AlignRight
        text: row.copied ? "Copied" : row.secret && !hover.hovered ? "●".repeat(Math.min(20, Math.max(8, row.value.length))) : row.value
        color: row.copied ? Tokens.colors.accentLabel : Tokens.colors.labelsSecondary
        font.pixelSize: row.secret && !hover.hovered && !row.copied ? Look.dotSize : 13
        font.family: row.monospace && hover.hovered && !row.copied ? "Noto Sans Mono" : Qt.application.font.family
        font.letterSpacing: row.secret && !hover.hovered && !row.copied ? Look.dotSpacing : 0
    }

    TextField {
        id: field
        visible: row.editing && !row.hasAccessory
        anchors.right: parent.right
        anchors.rightMargin: Look.detailInsetRight - 4
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(260, parent.width - name.implicitWidth - 40)
        placeholderText: row.placeholder
        horizontalAlignment: TextInput.AlignRight
        font.family: row.monospace ? "Noto Sans Mono" : Qt.application.font.family
    }

    // Sized to what of it shows, at the right.
    Row {
        id: extra
        anchors.right: parent.right
        anchors.rightMargin: Look.detailInsetRight
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6
    }

    Rectangle {
        x: Look.detailInsetLeft
        anchors.bottom: parent.bottom
        width: parent.width - Look.detailInsetLeft - Look.detailInsetRight
        height: 1
        visible: !row.last
        color: Tokens.colors.separatorVibrant
        opacity: Look.rowLine
    }
}
