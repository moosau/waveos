import QtQuick

// Pill switch with smooth thumb motion.
Item {
    id: root

    property bool checked: false
    signal toggled(bool checked)

    implicitWidth: 42
    implicitHeight: 24

    Rectangle {
        anchors.fill: parent
        radius: KitTokens.radiusPill
        color: root.checked ? KitTokens.accentPrimary : KitTokens.bgControlActive
        border.width: root.checked ? 0 : 1
        border.color: KitTokens.borderHairline

        Behavior on color { ColorAnimation { duration: KitTokens.motionInstant } }
    }

    Rectangle {
        id: thumb
        width: 20; height: 20; radius: 10
        y: 2
        x: root.checked ? (root.width - width - 2) : 2
        color: "#FFFFFF"
        border.width: 0.5
        border.color: Qt.rgba(0, 0, 0, 0.12)

        Behavior on x {
            NumberAnimation {
                duration: KitTokens.motionControl
                easing.type: Easing.OutBack
                easing.overshoot: KitTokens.reducedMotion ? 0 : 0.45
            }
        }
    }

    TapHandler {
        onTapped: {
            root.checked = !root.checked;
            root.toggled(root.checked);
        }
    }
}
