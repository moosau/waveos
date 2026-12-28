pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as QQC
import WaveOS.Design
import WaveOSClock

// World Clock's +: a popover under it with a search field, and the cities whose name (or
// country's) begins with what is typed, "City, Country", in a list. Return or a click
// adds the city marked; Escape closes it.
Popover {
    id: picker

    signal chosen(string zone)

    arrowDirection: Popover.NorthRight
    width: 300
    height: 360
    focus: true

    onOpened: {
        field.text = "";
        field.forceActiveFocus();
        list.currentIndex = 0;
    }

    function choose(index) {
        const item = results.model[index];
        if (item) {
            picker.chosen(item.zone);
            picker.close();
        }
    }

    Item {
        anchors.fill: parent

        SearchField {
            id: field
            x: 12
            y: 12
            width: parent.width - 24
            placeholderText: "Search"
            Keys.onDownPressed: list.incrementCurrentIndex()
            Keys.onUpPressed: list.decrementCurrentIndex()
            Keys.onReturnPressed: picker.choose(list.currentIndex)
            Keys.onEnterPressed: picker.choose(list.currentIndex)
            Keys.onEscapePressed: picker.close()
            onTextChanged: list.currentIndex = 0
        }

        QtObject {
            id: results
            readonly property var model: cities.search(field.text, 80)
        }

        ListView {
            id: list
            x: 6
            y: field.y + field.height + 8
            width: parent.width - 12
            height: parent.height - y - 8
            clip: true
            model: results.model
            boundsBehavior: Flickable.StopAtBounds
            highlightMoveDuration: 0
            QQC.ScrollBar.vertical: ScrollBar {}

            delegate: Item {
                id: row
                required property var modelData
                required property int index
                width: ListView.view.width
                height: 24

                Rectangle {
                    anchors.fill: parent
                    radius: 5
                    color: Tokens.colors.accent
                    visible: list.currentIndex === row.index
                }
                Text {
                    x: 10
                    width: parent.width - 20
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    text: row.modelData.city + (row.modelData.country ? ", " + row.modelData.country : "")
                    color: list.currentIndex === row.index ? "white" : Tokens.colors.labelsPrimary
                    font.pixelSize: WindowMetrics.body
                }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    onEntered: list.currentIndex = row.index
                    onClicked: picker.choose(row.index)
                }
            }

            Text {
                anchors.centerIn: parent
                visible: list.count === 0
                text: "No Results"
                color: Tokens.colors.labelsSecondary
                font.pixelSize: WindowMetrics.body
            }
        }
    }
}
