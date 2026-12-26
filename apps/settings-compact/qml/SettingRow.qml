import QtQuick
import WaveOS.Kit

// A settings row: title + optional description on the left, the
// control (toggle, slider, segmented, buttons) right-aligned.
Item {
    id: root

    property string title: ""
    property string subtitle: ""
    default property alias control: holder.data

    width: parent ? parent.width : 420
    implicitHeight: Math.max(34, leftCol.implicitHeight, holder.height)

    Row {
        anchors.fill: parent
        spacing: 16

        Column {
            id: leftCol
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(80, parent.width - holder.width - parent.spacing)
            spacing: 2

            Text {
                width: parent.width
                text: root.title
                elide: Text.ElideRight
                font.family: KitTokens.fontSans
                font.pixelSize: KitTokens.typeBody
                font.weight: Font.DemiBold
                color: KitTokens.textPrimary
            }
            Text {
                visible: root.subtitle.length > 0
                width: parent.width
                text: root.subtitle
                wrapMode: Text.WordWrap
                font.family: KitTokens.fontSans
                font.pixelSize: KitTokens.typeSubheadline
                color: KitTokens.textSecondary
            }
        }

        Item {
            id: holder
            anchors.verticalCenter: parent.verticalCenter
            width: childrenRect.width
            height: Math.max(24, childrenRect.height)
        }
    }
}
