import QtQuick
import WaveOS.Kit

Column {
    id: root
    width: parent ? parent.width : 680
    spacing: 16

    GroupedCard {
        width: parent.width
        padding: 14

        SettingRow {
            title: "Appearance"
            subtitle: "Light, Dark, or Automatic (dark from 19:00 to 07:00). Applies to the shell, liquid glass and controls."

            Segmented {
                width: 210
                options: ["Light", "Dark", "Auto"]
                currentIndex: Prefs.themeMode === "dark" ? 1 : (Prefs.themeMode === "auto" ? 2 : 0)
                onSelected: (index) => Prefs.themeMode = ["light", "dark", "auto"][index]
            }
        }

        Rectangle { width: parent.width; height: 1; color: KitTokens.borderHairline }

        SettingRow {
            title: "Accent Color"
            subtitle: "Used for primary actions, selections, focus rings and active highlights."

            Row {
                spacing: 8
                Repeater {
                    model: ["blue", "purple", "pink", "red", "orange", "yellow", "green", "graphite"]
                    delegate: Rectangle {
                        required property string modelData
                        width: 22; height: 22; radius: 11
                        color: KitTokens.dark ? KitTokens.accentPresets[modelData].dark
                                                : KitTokens.accentPresets[modelData].light
                        border.width: Prefs.accentName === modelData ? 2.5 : 1
                        border.color: Prefs.accentName === modelData ? KitTokens.textPrimary : KitTokens.borderHairline
                        scale: dotMouse.containsMouse ? 1.12 : (Prefs.accentName === modelData ? 1.08 : 1.0)
                        Behavior on scale { NumberAnimation { duration: KitTokens.motionInstant; easing.type: Easing.OutCubic } }
                        MouseArea {
                            id: dotMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Prefs.accentName = modelData
                        }
                    }
                }
            }
        }
    }

    GroupedCard {
        width: parent.width
        padding: 14

        Text {
            text: "Liquid Glass & Accessibility"
            font.family: KitTokens.fontSans
            font.pixelSize: KitTokens.typeHeadline
            font.weight: Font.DemiBold
            color: KitTokens.textPrimary
        }

        SettingRow {
            title: "Reduce Transparency"
            subtitle: "Swaps optical Liquid Glass surfaces for solid high-contrast materials."

            Toggle {
                checked: Prefs.reducedTransparency
                onToggled: (v) => Prefs.reducedTransparency = v
            }
        }

        Rectangle { width: parent.width; height: 1; color: KitTokens.borderHairline }

        SettingRow {
            title: "Reduce Motion"
            subtitle: "Replaces spring magnification and scale motion with brief, calm fades."

            Toggle {
                checked: Prefs.reducedMotion
                onToggled: (v) => Prefs.reducedMotion = v
            }
        }
    }

    // Live preview of the current appearance and glass material
    Column {
        width: parent.width
        spacing: 8

        Text {
            text: "PREVIEW"
            font.family: KitTokens.fontSans
            font.pixelSize: KitTokens.typeCaption
            font.weight: Font.DemiBold
            color: KitTokens.textTertiary
            leftPadding: 4
        }

        Item {
            width: parent.width
            height: 118

            Rectangle {
                anchors.fill: parent
                radius: 14
                gradient: Gradient {
                    GradientStop { position: 0.0; color: KitTokens.dark ? "#1B2440" : "#9CC4F2" }
                    GradientStop { position: 0.55; color: KitTokens.dark ? "#2E2050" : "#E9D9F5" }
                    GradientStop { position: 1.0; color: KitTokens.dark ? "#3A2438" : "#F7D9C4" }
                }
            }
            Rectangle {
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 10
                width: 96; height: 96; radius: 48
                color: KitTokens.accentPrimary
                opacity: 0.32
            }

            Row {
                anchors.centerIn: parent
                spacing: 10

                GlassSurface {
                    width: 250
                    height: 68
                    tier: "floating"
                    radius: 18
                }

                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8
                    Button { text: "Prominent"; variant: "prominent" }
                    Button { text: "Secondary"; variant: "secondary" }
                }
            }
        }
    }
}
