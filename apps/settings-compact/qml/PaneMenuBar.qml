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
            title: "Clock Format"
            subtitle: "12-hour clock with AM/PM, or 24-hour time."

            Segmented {
                width: 190
                options: ["12-Hour", "24-Hour"]
                currentIndex: Prefs.menuClock24h ? 1 : 0
                onSelected: (index) => Prefs.menuClock24h = index === 1
            }
        }

        Rectangle { width: parent.width; height: 1; color: KitTokens.borderHairline }

        SettingRow {
            title: "Show Weekday"
            subtitle: "Prefix the clock with the abbreviated day, e.g. “Fri 10:01 AM”."

            Toggle {
                checked: Prefs.menuShowWeekday
                onToggled: (v) => Prefs.menuShowWeekday = v
            }
        }

        Rectangle { width: parent.width; height: 1; color: KitTokens.borderHairline }

        SettingRow {
            title: "Show Date"
            subtitle: "Include the month and day in the Menu Bar clock."

            Toggle {
                checked: Prefs.menuShowDate
                onToggled: (v) => Prefs.menuShowDate = v
            }
        }
    }

    GroupedCard {
        width: parent.width
        padding: 14

        Text {
            text: "Status Icons"
            font.family: KitTokens.fontSans
            font.pixelSize: KitTokens.typeHeadline
            font.weight: Font.DemiBold
            color: KitTokens.textPrimary
        }

        SettingRow {
            title: "Search"
            subtitle: "Show the search icon that opens Search and the app launcher."

            Toggle {
                checked: Prefs.menuShowSearch
                onToggled: (v) => Prefs.menuShowSearch = v
            }
        }

        Rectangle { width: parent.width; height: 1; color: KitTokens.borderHairline }

        SettingRow {
            title: "Volume"
            subtitle: "Show a speaker icon; clicking it toggles mute."

            Toggle {
                checked: Prefs.menuShowVolume
                onToggled: (v) => Prefs.menuShowVolume = v
            }
        }

        Rectangle { width: parent.width; height: 1; color: KitTokens.borderHairline }

        SettingRow {
            title: "Network"
            subtitle: "Show Wi-Fi or Ethernet status; clicking opens Control Center."

            Toggle {
                checked: Prefs.menuShowNetwork
                onToggled: (v) => Prefs.menuShowNetwork = v
            }
        }
    }
}
