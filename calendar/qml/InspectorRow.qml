import QtQuick
import WaveOS.Design

// A group in the event inspector: a pale rounded panel on the popover's glass, as the
// inspector's title, place, times, invitees and notes each sit on their own. What is
// in it is stacked; what is hidden takes no room.
Rectangle {
    default property alias content: inner.data
    property real padding: 10

    width: parent ? parent.width : 0
    height: inner.implicitHeight + 2 * padding
    radius: 10
    color: Tokens.dark ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(0, 0, 0, 0.035)

    Column {
        id: inner
        x: parent.padding
        y: parent.padding
        width: parent.width - 2 * parent.padding
        spacing: 4
    }
}
