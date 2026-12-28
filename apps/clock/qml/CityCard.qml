import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSClock

// A city in World Clock's row: its clock's face, and under it the city and its time, the
// day and the difference from here ("Today, +6 HRS"), and today's sunrise and sunset
// there. A right click offers to remove it, as does selecting it and pressing Delete.
Item {
    id: card

    // {zone, city, ...} and the city now: {time, hour, minute, second, day, offset,
    // daytime, sunrise, sunset}.
    property var place: ({})
    property var now: ({})
    property bool selected: false

    signal removeRequested()
    signal clicked()

    width: Look.cardWidth
    height: Look.cardHeight

    Rectangle {
        anchors.fill: parent
        radius: Look.cardRadius
        color: Tokens.dark ? Look.cardDark : Look.cardLight
        border.width: card.selected ? 2 : 0
        border.color: Tokens.colors.accent
    }

    ClockFace {
        anchors.horizontalCenter: parent.horizontalCenter
        y: Look.faceTop
        width: Look.faceSize
        height: Look.faceSize
        hour: card.now.hour || 0
        minute: card.now.minute || 0
        second: card.now.second || 0
        daytime: card.now.daytime !== false
    }

    Column {
        x: 6
        y: Look.cardLinesTop
        width: parent.width - 12

        Text {
            width: card.width - 12
            height: Look.cardLineHeight
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: (card.place.city || "") + ", " + (card.now.time || "")
            color: Tokens.colors.labelsPrimary
            font.pixelSize: Look.cardFontSize
            font.weight: Font.Medium
            // A long name is set smaller rather than cut short.
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 10
        }
        Repeater {
            model: [
                (card.now.day || "") + ", " + (card.now.offset || ""),
                card.now.sunrise ? "Sunrise: " + card.now.sunrise : "",
                card.now.sunset ? "Sunset: " + card.now.sunset : ""
            ]
            Text {
                required property string modelData
                width: card.width - 12
                height: Look.cardLineHeight
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: modelData
                color: Tokens.colors.labelsSecondary
                font.pixelSize: Look.cardFontSize
                elide: Text.ElideRight
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPressed: mouse => {
            card.clicked();
            if (mouse.button === Qt.RightButton)
                menu.popup();
        }
    }

    Menu {
        id: menu
        popupType: T.Popup.Window
        MenuItem {
            text: "Remove " + (card.place.city || "")
            onTriggered: card.removeRequested()
        }
    }
}
