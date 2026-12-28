import QtQuick
import WaveOS.Design
import WaveOSPasswords

// A grey rounded card of the detail, its rows in a column.
Rectangle {
    id: card

    default property alias content: rows.data

    implicitHeight: rows.implicitHeight
    radius: Look.cardRadius
    color: Tokens.dark ? Look.cardDark : Look.cardLight

    Column {
        id: rows
        width: parent.width
    }
}
