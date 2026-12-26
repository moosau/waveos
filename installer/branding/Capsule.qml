import QtQuick

// A button with rounded ends: filled with the accent colour when it is the way on, quiet
// otherwise.
Rectangle {
    id: button

    property string text: ""
    property bool primary: false
    property bool active: true
    signal pressed

    implicitWidth: Math.max(Look.buttonMinWidth, caption.implicitWidth + 2 * Look.buttonPadding)
    implicitHeight: Look.buttonHeight
    radius: height / 2
    color: primary ? Look.accent : Look.quietButton
    opacity: !active ? 0.35 : (press.pressed ? 0.75 : (pointer.hovered ? 0.9 : 1))

    Behavior on opacity {
        NumberAnimation { duration: Look.quick }
    }
    Text {
        id: caption
        anchors.centerIn: parent
        // The installer marks a letter of some labels for the keyboard with "&".
        text: button.text.replace("&", "")
        color: button.primary ? Look.accentText : Look.text
        font.pixelSize: Look.textSize
        font.weight: Font.Medium
    }
    HoverHandler {
        id: pointer
        cursorShape: button.active ? Qt.PointingHandCursor : Qt.ArrowCursor
    }
    TapHandler {
        id: press
        enabled: button.active
        onTapped: button.pressed()
    }
}
