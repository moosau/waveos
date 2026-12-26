pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design
import WaveOSContacts

// A group of a card's fields: a darker
// rounded panel on its colour, each field its label in white over its value, a hairline
// between them. A field with a link (an e-mail address, a web page, a telephone number) opens
// it when clicked.
Rectangle {
    id: group

    // Each: {label, value, link}.
    property var fields: []

    width: Look.groupWidth
    height: column.height
    radius: Look.groupRadius
    color: Qt.rgba(0, 0, 0, 0.25)
    visible: fields.length > 0

    Column {
        id: column
        width: parent.width
        Repeater {
            model: group.fields
            Item {
                id: field
                required property var modelData
                required property int index
                width: column.width
                height: words.height + 21
                Column {
                    id: words
                    x: 14
                    y: 10.5
                    width: parent.width - 28
                    Text {
                        text: field.modelData.label
                        color: "white"
                        font.pixelSize: Look.fieldSize
                    }
                    Text {
                        width: parent.width
                        wrapMode: Text.Wrap
                        text: field.modelData.value
                        color: Qt.rgba(1, 1, 1, 0.7)
                        font.pixelSize: Look.fieldSize
                    }
                }
                Rectangle {
                    visible: field.index > 0
                    x: 14
                    width: parent.width - 28
                    height: 1
                    color: Qt.rgba(0, 0, 0, 0.05)
                }
                MouseArea {
                    anchors.fill: parent
                    enabled: !!field.modelData.link
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: Qt.openUrlExternally(field.modelData.link)
                }
            }
        }
    }
}
