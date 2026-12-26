import QtQuick
import WaveOS.Kit

// Control Center connectivity / quick-state tile. Turns accent-coloured while
// active and stays neutral while off.
Item {
    id: root

    property string icon: "wifi"
    property string title: ""
    property string subtitle: ""
    property bool checked: false
    property bool available: true

    signal toggled(bool on)

    implicitHeight: 56

    Rectangle {
        anchors.fill: parent
        radius: 13
        color: root.checked
            ? Qt.rgba(KitTokens.accentPrimary.r, KitTokens.accentPrimary.g, KitTokens.accentPrimary.b, 0.92)
            : KitTokens.bgControl
        border.width: 1
        border.color: root.checked ? Qt.rgba(1, 1, 1, 0.16) : KitTokens.borderHairline
        opacity: root.available ? 1.0 : 0.62

        Behavior on color { ColorAnimation { duration: KitTokens.motionInstant } }

        Row {
            anchors.fill: parent
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            spacing: 7

            Rectangle {
                width: 28
                height: 28
                radius: 14
                anchors.verticalCenter: parent.verticalCenter
                color: root.checked
                    ? Qt.rgba(1, 1, 1, 0.24)
                    : KitTokens.bgControlActive

                Icon {
                    anchors.centerIn: parent
                    name: root.icon
                    size: 14
                    color: root.checked ? "#FFFFFF" : KitTokens.textPrimary
                }
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 35
                spacing: 1

                Text {
                    text: root.title
                    width: parent.width
                    elide: Text.ElideRight
                    font.family: KitTokens.fontSans
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    color: root.checked ? "#FFFFFF" : KitTokens.textPrimary
                }
                Text {
                    text: root.subtitle
                    width: parent.width
                    elide: Text.ElideRight
                    font.family: KitTokens.fontSans
                    font.pixelSize: KitTokens.typeSubheadline
                    color: root.checked ? Qt.rgba(1, 1, 1, 0.8) : KitTokens.textSecondary
                }
            }
        }
    }

    HoverHandler {
        id: hover
        cursorShape: root.available ? Qt.PointingHandCursor : Qt.ArrowCursor
    }
    TapHandler {
        enabled: root.available
        onTapped: {
            if (root.available)
                root.toggled(!root.checked);
        }
    }
}
