import QtQuick

// Liquid Glass capsule search field with placeholder and clear button.
Item {
    id: root

    property alias text: input.text
    property string placeholderText: "Search"
    property Item backdropSource: null

    signal textUpdated(string text)

    implicitWidth: 220
    implicitHeight: 34

    GlassSurface {
        anchors.fill: parent
        tier: "control"
        radius: KitTokens.radiusPill
        backdropSource: root.backdropSource
        shadowEnabled: false
    }

    Rectangle {
        visible: input.activeFocus
        anchors.fill: parent
        anchors.margins: -2
        radius: KitTokens.radiusPill
        color: "transparent"
        border.width: 2.5
        border.color: KitTokens.borderFocus
    }

    Row {
        anchors.fill: parent
        anchors.leftMargin: KitTokens.space3
        anchors.rightMargin: KitTokens.space2
        spacing: KitTokens.space2

        Text {
            text: "⌕"
            font.family: KitTokens.fontSans
            font.pixelSize: 14
            color: KitTokens.textSecondary
            anchors.verticalCenter: parent.verticalCenter
        }

        Item {
            width: parent.width - 20 - (clearBtn.visible ? 22 : 0)
            height: parent.height

            Text {
                visible: input.text.length === 0
                anchors.verticalCenter: parent.verticalCenter
                text: root.placeholderText
                font.family: KitTokens.fontSans
                font.pixelSize: KitTokens.typeBody
                color: KitTokens.textTertiary
            }

            TextInput {
                id: input
                anchors.fill: parent
                verticalAlignment: TextInput.AlignVCenter
                font.family: KitTokens.fontSans
                font.pixelSize: KitTokens.typeBody
                color: KitTokens.textPrimary
                selectionColor: KitTokens.accentSoft
                selectedTextColor: KitTokens.textPrimary
                clip: true
                onTextChanged: root.textUpdated(text)
            }
        }

        Rectangle {
            id: clearBtn
            visible: input.text.length > 0
            width: 16; height: 16; radius: 8
            anchors.verticalCenter: parent.verticalCenter
            color: KitTokens.bgControlHover

            Text {
                anchors.centerIn: parent
                text: "×"
                font.pixelSize: 11
                color: KitTokens.textPrimary
            }

            TapHandler { onTapped: input.text = "" }
        }
    }
}
