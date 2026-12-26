import QtQuick

// Software brightness veil over application windows (used on machines without
// a hardware-controllable backlight, such as the development VM).
Item {
    id: root
    Rectangle {
        anchors.fill: parent
        color: "#000000"
        opacity: Math.max(0.0, Math.min(0.85, 1.0 - Shell.brightness))
    }
}
