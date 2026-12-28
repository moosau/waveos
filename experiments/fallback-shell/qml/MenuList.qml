import QtQuick
import WaveOS.Kit
import WaveOS.FallbackShell

// Vertical popover menu list used by the WaveOS Menu and global app menus.
Column {
    id: root

    property var items: []

    spacing: 1

    Repeater {
        model: root.items

        delegate: Item {
            id: rowItem
            required property var modelData

            width: root.width
            height: modelData.separator ? 9 : 28

            // Separator
            Rectangle {
                visible: rowItem.modelData.separator === true
                anchors.verticalCenter: parent.verticalCenter
                x: 10
                width: parent.width - 20
                height: 1
                color: KitTokens.borderHairline
            }

            // Menu row
            Rectangle {
                visible: rowItem.modelData.separator !== true
                anchors.fill: parent
                anchors.leftMargin: 5
                anchors.rightMargin: 5
                radius: 6
                color: (mouse.containsMouse && !rowItem.modelData.disabled)
                    ? KitTokens.accentPrimary
                    : "transparent"
                Behavior on color { ColorAnimation { duration: KitTokens.motionInstant } }

                Row {
                    anchors.fill: parent
                    anchors.leftMargin: 7
                    anchors.rightMargin: 8
                    spacing: 8

                    Item {
                        width: 16
                        height: 16
                        anchors.verticalCenter: parent.verticalCenter
                        Icon {
                            anchors.centerIn: parent
                            visible: !!rowItem.modelData.icon
                            name: rowItem.modelData.icon || "circle"
                            size: 13
                            color: mouse.containsMouse && !rowItem.modelData.disabled
                                ? "#FFFFFF"
                                : (rowItem.modelData.disabled ? KitTokens.textTertiary : KitTokens.textPrimary)
                        }
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 16 - 8 - (shortcutText.visible ? shortcutText.implicitWidth + 12 : 0)
                        text: rowItem.modelData.label || ""
                        elide: Text.ElideRight
                        font.family: KitTokens.fontSans
                        font.pixelSize: KitTokens.typeBody
                        color: mouse.containsMouse && !rowItem.modelData.disabled
                            ? "#FFFFFF"
                            : (rowItem.modelData.disabled ? KitTokens.textTertiary : KitTokens.textPrimary)
                    }

                    Text {
                        id: shortcutText
                        visible: !!rowItem.modelData.shortcut
                        anchors.verticalCenter: parent.verticalCenter
                        text: rowItem.modelData.shortcut || ""
                        font.family: KitTokens.fontSans
                        font.pixelSize: KitTokens.typeSubheadline
                        color: mouse.containsMouse && !rowItem.modelData.disabled
                            ? Qt.rgba(1, 1, 1, 0.8)
                            : KitTokens.textTertiary
                    }
                }

                MouseArea {
                    id: mouse
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: !rowItem.modelData.disabled
                    cursorShape: rowItem.modelData.disabled ? Qt.ArrowCursor : Qt.PointingHandCursor
                    onClicked: {
                        if (rowItem.modelData.action)
                            rowItem.modelData.action();
                        if (ShellState.isMenu(ShellState.panel))
                            ShellState.closePanels();
                    }
                }
            }
        }
    }
}
