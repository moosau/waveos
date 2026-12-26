import QtQuick
import QtQuick.Controls

// A list to pick one thing from, on a soft panel: the one picked is marked with a rounded
// bar of the accent colour.
Rectangle {
    id: pick

    property alias model: list.model
    // The name of what each entry shows.
    property string role: "label"
    property int picked: -1
    signal chosen(int index, string name)

    radius: Look.listRadius
    color: Look.list
    border.width: 1
    border.color: Look.fieldBorder

    // The one picked is kept in sight, from the start and when it changes from outside.
    function show(index) {
        list.positionViewAtIndex(index, ListView.Contain);
    }
    onPickedChanged: Qt.callLater(show, picked)
    Component.onCompleted: Qt.callLater(show, picked)

    ListView {
        id: list
        anchors.fill: parent
        anchors.margins: 6
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar {}

        delegate: Item {
            id: row
            required property int index
            required property var model

            width: list.width
            height: Look.rowHeight

            Rectangle {
                anchors.fill: parent
                anchors.rightMargin: 8
                radius: Look.rowRadius
                color: row.index === pick.picked ? Look.accent : (pointer.hovered ? Look.rowHover : "transparent")
            }
            Text {
                anchors {
                    left: parent.left
                    leftMargin: 10
                    right: parent.right
                    rightMargin: 18
                    verticalCenter: parent.verticalCenter
                }
                elide: Text.ElideRight
                text: row.model[pick.role] ?? ""
                color: row.index === pick.picked ? Look.accentText : Look.text
                font.pixelSize: Look.textSize
            }
            HoverHandler {
                id: pointer
            }
            TapHandler {
                onTapped: pick.chosen(row.index, row.model[pick.role] ?? "")
            }
        }
    }
}
