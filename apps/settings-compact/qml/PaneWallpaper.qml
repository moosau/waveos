import QtQuick
import WaveOS.Kit

Column {
    id: root
    width: parent ? parent.width : 680
    spacing: 16

    readonly property var choices: [
        { id: "golden-gate", title: "Golden Gate", desc: "Sunset photograph over the bay" },
        { id: "golden-gate-dusk", title: "Golden Gate Dusk", desc: "Twilight-tinted Golden Gate" },
        { id: "aurora", title: "Aurora", desc: "Procedural color-field gradient" }
    ]

    // Large current wallpaper preview
    Rectangle {
        width: parent.width
        height: 230
        radius: 16
        color: KitTokens.bgGrouped
        border.width: 1
        border.color: KitTokens.borderHairline
        clip: true

        Rectangle {
            anchors.fill: parent
            visible: Prefs.wallpaper === "aurora"
            gradient: Gradient {
                orientation: Gradient.Vertical
                GradientStop { position: 0.0; color: KitTokens.dark ? "#070B18" : "#B8DCFF" }
                GradientStop { position: 0.5; color: KitTokens.dark ? "#161338" : "#E4D8FF" }
                GradientStop { position: 1.0; color: KitTokens.dark ? "#251228" : "#FDE2C8" }
            }
        }
        Rectangle {
            visible: Prefs.wallpaper === "aurora"
            radius: 130
            x: parent.width * 0.58; y: -50
            width: 260; height: 260
            color: KitTokens.accentPrimary
            opacity: 0.4
        }
        Image {
            anchors.fill: parent
            visible: Prefs.wallpaper !== "aurora"
            source: Backend.wallpaperUrl(Prefs.wallpaper)
            fillMode: Image.PreserveAspectCrop
            smooth: true
        }
        Rectangle {
            anchors.fill: parent
            visible: Prefs.wallpaper === "golden-gate-dusk"
            color: "#08101F"
            opacity: 0.48
        }
        Rectangle {
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            anchors.margins: 12
            width: caption.implicitWidth + 22
            height: 28
            radius: 14
            color: Qt.rgba(0, 0, 0, 0.42)
            Text {
                id: caption
                anchors.centerIn: parent
                text: "Current Wallpaper"
                font.family: KitTokens.fontSans
                font.pixelSize: 12
                font.weight: Font.Medium
                color: "#FFFFFF"
            }
        }
    }

    GroupedCard {
        width: parent.width
        padding: 14

        Text {
            text: "Choose a Wallpaper"
            font.family: KitTokens.fontSans
            font.pixelSize: KitTokens.typeHeadline
            font.weight: Font.DemiBold
            color: KitTokens.textPrimary
        }
        Text {
            width: parent.width
            text: "The desktop image sits behind every Liquid Glass surface, so its light and color feed the refraction and frosting."
            wrapMode: Text.WordWrap
            font.family: KitTokens.fontSans
            font.pixelSize: KitTokens.typeSubheadline
            color: KitTokens.textSecondary
        }

        Row {
            id: choicesRow
            width: parent.width
            spacing: 12

            Repeater {
                model: root.choices

                delegate: Item {
                    id: tile
                    required property var modelData
                    width: (choicesRow.width - choicesRow.spacing * 2) / 3
                    height: 150

                    Rectangle {
                        id: preview
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: 112
                        radius: 12
                        color: KitTokens.bgGrouped
                        clip: true
                        border.width: Prefs.wallpaper === tile.modelData.id ? 2.5 : 1
                        border.color: Prefs.wallpaper === tile.modelData.id ? KitTokens.accentPrimary : KitTokens.borderHairline

                        Rectangle {
                            anchors.fill: parent
                            visible: tile.modelData.id === "aurora"
                            gradient: Gradient {
                                orientation: Gradient.Vertical
                                GradientStop { position: 0.0; color: KitTokens.dark ? "#070B18" : "#B8DCFF" }
                                GradientStop { position: 0.5; color: KitTokens.dark ? "#161338" : "#E4D8FF" }
                                GradientStop { position: 1.0; color: KitTokens.dark ? "#251228" : "#FDE2C8" }
                            }
                        }
                        Rectangle {
                            visible: tile.modelData.id === "aurora"
                            x: preview.width * 0.56; y: -28
                            width: 140; height: 140; radius: 70
                            color: KitTokens.accentPrimary
                            opacity: 0.4
                        }
                        Image {
                            anchors.fill: parent
                            visible: tile.modelData.id !== "aurora"
                            source: tile.modelData.id === "aurora" ? "" : Backend.wallpaperUrl(tile.modelData.id)
                            fillMode: Image.PreserveAspectCrop
                            smooth: true
                            asynchronous: true
                        }
                        Rectangle {
                            anchors.fill: parent
                            visible: tile.modelData.id === "golden-gate-dusk"
                            color: "#08101F"
                            opacity: 0.48
                        }
                        scale: tileMouse.containsMouse ? 1.02 : 1.0
                        Behavior on scale { NumberAnimation { duration: KitTokens.motionInstant; easing.type: Easing.OutCubic } }
                    }

                    Text {
                        anchors.top: preview.bottom
                        anchors.topMargin: 6
                        width: parent.width
                        text: tile.modelData.title
                        elide: Text.ElideRight
                        font.family: KitTokens.fontSans
                        font.pixelSize: KitTokens.typeBody
                        font.weight: Prefs.wallpaper === tile.modelData.id ? Font.DemiBold : Font.Medium
                        color: KitTokens.textPrimary
                    }
                    Text {
                        anchors.top: preview.bottom
                        anchors.topMargin: 23
                        width: parent.width
                        text: tile.modelData.desc
                        elide: Text.ElideRight
                        font.family: KitTokens.fontSans
                        font.pixelSize: KitTokens.typeSubheadline
                        color: KitTokens.textSecondary
                    }

                    MouseArea {
                        id: tileMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Prefs.wallpaper = tile.modelData.id
                    }
                }
            }
        }
    }

    Text {
        width: parent.width
        text: "Golden Gate photograph: Lucas Amaral, CC BY-SA 3.0 (Wikimedia Commons). Aurora and the app icon set are original WaveOS artwork."
        wrapMode: Text.WordWrap
        font.family: KitTokens.fontSans
        font.pixelSize: KitTokens.typeCaption
        color: KitTokens.textTertiary
    }
}
