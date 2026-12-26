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
            title: "Do Not Disturb"
            subtitle: "Silence notification banners while still collecting them in Notification Center."

            Toggle {
                checked: Prefs.dnd
                onToggled: (v) => Prefs.dnd = v
            }
        }

        Rectangle { width: parent.width; height: 1; color: KitTokens.borderHairline }

        SettingRow {
            title: "Banner Duration"
            subtitle: "How long notification banners stay on screen before moving to Notification Center."

            ValueSlider {
                from: 2000; to: 12000; step: 500; decimals: 1; suffix: " s"
                value: Prefs.bannerTimeoutMs / 1000.0
                onMoved: (v) => Prefs.bannerTimeoutMs = Math.round(v * 1000)
            }
        }
    }

    GroupedCard {
        width: parent.width
        padding: 14

        Text {
            text: "Notification Center"
            font.family: KitTokens.fontSans
            font.pixelSize: KitTokens.typeHeadline
            font.weight: Font.DemiBold
            color: KitTokens.textPrimary
        }
        Text {
            width: parent.width
            text: "WaveOS Shell implements the freedesktop notification service. Click the Menu Bar clock to open Notification Center and widgets; banners appear in the top-right corner."
            wrapMode: Text.WordWrap
            font.family: KitTokens.fontSans
            font.pixelSize: KitTokens.typeSubheadline
            color: KitTokens.textSecondary
        }

        Row {
            spacing: 10
            Button {
                text: "Send Test Notification"
                variant: "prominent"
                onClicked: Backend.sendTestNotification()
            }
            Button {
                text: "Clear All Notifications"
                variant: "secondary"
                onClicked: Backend.clearNotifications()
            }
        }
    }
}
