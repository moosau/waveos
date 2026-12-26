import QtQuick
import QtQuick.Controls

// A line to type in, with its name above it and, when something is wrong with what was
// typed, a line saying so under it.
Column {
    id: field

    property string label: ""
    property alias text: input.text
    // What the field holds as the installer knows it; a change made there, such as an
    // account name worked out from the full name, is shown here.
    property string value: ""
    onValueChanged: if (input.text !== value) input.text = value
    property bool secret: false
    property string hint: ""
    property string problem: ""
    signal edited(string text)

    spacing: 5

    Text {
        visible: field.label.length > 0
        text: field.label
        color: Look.textDim
        font.pixelSize: Look.smallSize
        font.weight: Font.Medium
    }
    Rectangle {
        width: field.width
        height: Look.fieldHeight
        radius: Look.fieldRadius
        color: Look.field
        border.width: input.activeFocus ? 2 : 1
        border.color: input.activeFocus ? Look.accent : Look.fieldBorder

        // The toolkit's own field, for the cursor, selection and keys it brings; nothing
        // of its look is kept.
        TextField {
            id: input
            anchors.fill: parent
            leftPadding: 12
            rightPadding: 12
            topPadding: 0
            bottomPadding: 0
            verticalAlignment: TextInput.AlignVCenter
            color: Look.text
            selectionColor: Look.accent
            selectedTextColor: Look.accentText
            placeholderText: field.hint
            placeholderTextColor: Look.textDim
            font.pixelSize: Look.textSize
            echoMode: field.secret ? TextInput.Password : TextInput.Normal
            selectByMouse: true
            background: null
            onTextEdited: field.edited(text)
        }
    }
    Text {
        visible: field.problem.length > 0
        width: field.width
        wrapMode: Text.WordWrap
        text: field.problem
        color: Look.warning
        font.pixelSize: Look.smallSize
    }
}
