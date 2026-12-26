import QtQuick
import WaveOS.Kit

// Segmented control with a sliding thumb (clean OutCubic, no bounce).
Item {
    id: root

    property var options: []
    property int currentIndex: 0
    signal selected(int index)

    width: 190
    implicitWidth: width
    implicitHeight: 28

    Rectangle {
        anchors.fill: parent
        radius: 8
        color: KitTokens.bgControl
        border.width: 1
        border.color: KitTokens.borderHairline
    }

    Rectangle {
        id: thumb
        readonly property real segW: (root.width - 4) / Math.max(1, root.options.length)
        x: 2 + Math.max(0, Math.min(root.options.length - 1, root.currentIndex)) * segW
        y: 2
        width: segW
        height: root.height - 4
        radius: 6
        color: KitTokens.bgContent
        border.width: 1
        border.color: KitTokens.borderHairline

        Behavior on x {
            NumberAnimation {
                duration: KitTokens.motionControl
                easing.type: Easing.OutCubic
            }
        }
    }

    Row {
        anchors.fill: parent

        Repeater {
            model: root.options

            delegate: Item {
                id: seg
                required property string modelData
                required property int index

                width: parent.width / Math.max(1, root.options.length)
                height: parent.height

                Text {
                    anchors.centerIn: parent
                    text: seg.modelData
                    font.family: KitTokens.fontSans
                    font.pixelSize: 12
                    font.weight: seg.index === root.currentIndex ? Font.DemiBold : Font.Medium
                    color: seg.index === root.currentIndex ? KitTokens.textPrimary : KitTokens.textSecondary
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.selected(seg.index)
                }
            }
        }
    }
}
