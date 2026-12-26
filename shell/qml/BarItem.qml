import QtQuick
import WaveOSShell

// One thing in the menu bar that can be pressed: a capsule comes up behind it while it is
// pressed or its menu is open. What it shows is whatever is placed inside it.
Item {
    id: item

    // Its menu is open.
    property bool open: false
    property int padding: Look.barItemPadding
    // How far the capsule reaches past the item at each side.
    property int outset: 0
    // How far what it shows sits above the middle of the bar. Text does, signs do not.
    property int rise: 0
    property alias spacing: slot.spacing
    default property alias content: slot.data
    signal pressed
    // The pointer came over it; the bar uses this to move between open menus.
    signal entered
    // A press of the other buttons, for an item that does something with them (another
    // app's status icon): Qt.RightButton or Qt.MiddleButton.
    signal otherPressed(int button)
    property bool takesOtherButtons: false

    implicitWidth: slot.implicitWidth + 2 * padding
    width: implicitWidth
    height: Look.barHeight

    Rectangle {
        x: -item.outset
        width: item.width + 2 * item.outset
        height: Look.barCapsuleHeight
        anchors.verticalCenter: parent.verticalCenter
        radius: height / 2
        color: Look.barCapsule
        border.width: 1
        border.color: Look.barCapsuleRim
        visible: item.open || press.pressed
    }

    Row {
        id: slot
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -item.rise
    }

    HoverHandler {
        onHoveredChanged: if (hovered) item.entered()
    }
    // A pen's touch comes twice: as a tablet press, then as the mouse press Qt makes of
    // it. Opened on the first, the menu took the second for a press outside it and closed
    // at once. So a pen's press is told once both have come, and only once; any other
    // press is told at once, which a menu opened by the mouse needs.
    TapHandler {
        id: press
        gesturePolicy: TapHandler.ReleaseWithinBounds
        onPressedChanged: {
            if (!pressed) {
                return;
            }
            if (point.device.type === PointerDevice.Stylus || point.device.type === PointerDevice.Airbrush) {
                Qt.callLater(item.pressed);
            } else {
                item.pressed();
            }
        }
    }
    TapHandler {
        enabled: item.takesOtherButtons
        acceptedButtons: Qt.RightButton | Qt.MiddleButton
        gesturePolicy: TapHandler.ReleaseWithinBounds
        onPressedChanged: if (pressed) item.otherPressed(point.pressedButtons & Qt.MiddleButton ? Qt.MiddleButton : Qt.RightButton)
    }
}
