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
            title: "Brightness"
            subtitle: "Dims application windows while keeping the Menu Bar and Dock legible (software veil on machines without a controllable backlight)."

            ValueSlider {
                from: 0.15; to: 1.0; step: 0.01; decimals: 0; suffix: "%"; displayScale: 100
                value: Prefs.brightness
                onMoved: (v) => Prefs.brightness = v
            }
        }
    }

    GroupedCard {
        width: parent.width
        padding: 14

        Text {
            text: "Display"
            font.family: KitTokens.fontSans
            font.pixelSize: KitTokens.typeHeadline
            font.weight: Font.DemiBold
            color: KitTokens.textPrimary
        }

        SettingRow {
            title: "Resolution"
            Text {
                text: (Backend.screenInfo.resolution || "—")
                font.family: KitTokens.fontSans
                font.pixelSize: KitTokens.typeBody
                color: KitTokens.textPrimary
            }
        }
        Rectangle { width: parent.width; height: 1; color: KitTokens.borderHairline }
        SettingRow {
            title: "Refresh Rate"
            Text {
                text: (Backend.screenInfo.refreshRate || "—")
                font.family: KitTokens.fontSans
                font.pixelSize: KitTokens.typeBody
                color: KitTokens.textPrimary
            }
        }
        Rectangle { width: parent.width; height: 1; color: KitTokens.borderHairline }
        SettingRow {
            title: "Scale"
            Text {
                text: (Backend.screenInfo.scale || "1.0×")
                font.family: KitTokens.fontSans
                font.pixelSize: KitTokens.typeBody
                color: KitTokens.textPrimary
            }
        }
        Rectangle { width: parent.width; height: 1; color: KitTokens.borderHairline }
        SettingRow {
            title: "Output"
            Text {
                text: (Backend.screenInfo.name || "default")
                font.family: KitTokens.fontSans
                font.pixelSize: KitTokens.typeBody
                color: KitTokens.textPrimary
            }
        }
    }
}
