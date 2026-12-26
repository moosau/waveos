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
            title: "Icon Size"
            subtitle: "Base size of each Dock icon (the glass capsule scales with it)."

            ValueSlider {
                from: 36; to: 68; step: 1; decimals: 0; suffix: " px"
                value: Prefs.dockSize
                onMoved: (v) => Prefs.dockSize = Math.round(v)
            }
        }

        Rectangle { width: parent.width; height: 1; color: KitTokens.borderHairline }

        SettingRow {
            title: "Position on Screen"
            subtitle: "Place the floating Dock on the bottom edge or either side."

            Segmented {
                width: 220
                options: ["Bottom", "Left", "Right"]
                currentIndex: Prefs.dockPosition === "left" ? 1 : (Prefs.dockPosition === "right" ? 2 : 0)
                onSelected: (index) => Prefs.dockPosition = ["bottom", "left", "right"][index]
            }
        }

        Rectangle { width: parent.width; height: 1; color: KitTokens.borderHairline }

        SettingRow {
            title: "Magnification"
            subtitle: "Grow nearby icons smoothly as the pointer moves across the Dock."

            Toggle {
                checked: Prefs.dockMagnification
                onToggled: (v) => Prefs.dockMagnification = v
            }
        }

        SettingRow {
            title: "Magnification Strength"
            subtitle: "Maximum growth of the icon under the pointer."
            opacity: Prefs.dockMagnification ? 1.0 : 0.45

            ValueSlider {
                enabled: Prefs.dockMagnification
                from: 0.0; to: 0.6; step: 0.02; decimals: 2
                value: Prefs.dockMagnifyAmount
                onMoved: (v) => Prefs.dockMagnifyAmount = v
            }
        }
    }

    GroupedCard {
        width: parent.width
        padding: 14

        Text {
            text: "Items & Feedback"
            font.family: KitTokens.fontSans
            font.pixelSize: KitTokens.typeHeadline
            font.weight: Font.DemiBold
            color: KitTokens.textPrimary
        }

        SettingRow {
            title: "Show Running Indicators"
            subtitle: "Display the small dot beneath apps that have open windows."

            Toggle {
                checked: Prefs.dockShowIndicators
                onToggled: (v) => Prefs.dockShowIndicators = v
            }
        }

        Rectangle { width: parent.width; height: 1; color: KitTokens.borderHairline }

        SettingRow {
            title: "Animate Launch"
            subtitle: "Bounce an icon gently when it launches a new app."

            Toggle {
                checked: Prefs.dockAnimateLaunch
                onToggled: (v) => Prefs.dockAnimateLaunch = v
            }
        }

        Rectangle { width: parent.width; height: 1; color: KitTokens.borderHairline }

        SettingRow {
            title: "Downloads & Trash"
            subtitle: "Show the Downloads and Trash stacks at the end of the Dock."

            Toggle {
                checked: Prefs.dockShowFolders
                onToggled: (v) => Prefs.dockShowFolders = v
            }
        }
    }
}
