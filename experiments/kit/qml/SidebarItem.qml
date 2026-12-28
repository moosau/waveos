import QtQuick

// Pill navigation row inside FloatingSidebar.
Item {
    id: root

    property string text: ""
    property string iconGlyph: ""
    property string badgeText: ""
    property bool selected: false

    signal clicked()

    width: parent ? parent.width : 200
    height: 32

    Rectangle {
        anchors.fill: parent
        radius: KitTokens.radiusControl
        color: root.selected
            ? KitTokens.accentSoft
            : (hoverHandler.hovered ? KitTokens.bgControlHover : "transparent")

        Behavior on color { ColorAnimation { duration: KitTokens.motionInstant } }
    }

    Row {
        anchors.fill: parent
        anchors.leftMargin: KitTokens.space2 + 2
        anchors.rightMargin: KitTokens.space2 + 2
        spacing: KitTokens.space2

        Text {
            visible: root.iconGlyph.length > 0
            text: root.iconGlyph
            font.family: KitTokens.fontSans
            font.pixelSize: 13
            color: root.selected ? KitTokens.accentPrimary : KitTokens.textSecondary
            anchors.verticalCenter: parent.verticalCenter
        }

        Text {
            text: root.text
            font.family: KitTokens.fontSans
            font.pixelSize: KitTokens.typeBody
            font.weight: root.selected ? Font.DemiBold : Font.Normal
            color: root.selected ? KitTokens.accentPrimary : KitTokens.textPrimary
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideRight
            width: parent.width - (root.iconGlyph.length > 0 ? 22 : 0) - (badgePill.visible ? badgePill.width + KitTokens.space2 : 0)
        }

        Rectangle {
            id: badgePill
            visible: root.badgeText.length > 0
            anchors.verticalCenter: parent.verticalCenter
            height: 18
            width: Math.max(18, badgeLabel.implicitWidth + 10)
            radius: KitTokens.radiusPill
            color: root.selected ? KitTokens.accentPrimary : KitTokens.bgControl

            Text {
                id: badgeLabel
                anchors.centerIn: parent
                text: root.badgeText
                font.family: KitTokens.fontSans
                font.pixelSize: KitTokens.typeCaption
                font.weight: Font.DemiBold
                color: root.selected ? KitTokens.accentOnPrimary : KitTokens.textSecondary
            }
        }
    }

    HoverHandler { id: hoverHandler }
    TapHandler { onTapped: root.clicked() }
}
