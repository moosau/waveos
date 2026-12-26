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
            title: "Reduce Transparency"
            subtitle: "Use solid, high-contrast materials in place of optical Liquid Glass across shell surfaces and first-party apps."

            Toggle {
                checked: Prefs.reducedTransparency
                onToggled: (v) => Prefs.reducedTransparency = v
            }
        }

        Rectangle { width: parent.width; height: 1; color: KitTokens.borderHairline }

        SettingRow {
            title: "Reduce Motion"
            subtitle: "Disable Dock magnification and replace spring transitions with brief, calm cross-fades."

            Toggle {
                checked: Prefs.reducedMotion
                onToggled: (v) => Prefs.reducedMotion = v
            }
        }
    }

    GroupedCard {
        width: parent.width
        padding: 14

        SettingRow {
            title: "Dock Magnification"
            subtitle: "Hover growth of Dock icons. Turning this off keeps icons at their base size."

            Toggle {
                checked: Prefs.dockMagnification
                onToggled: (v) => Prefs.dockMagnification = v
            }
        }
    }

    Text {
        width: parent.width
        text: "WaveOS respects Reduce Motion for transitions and spring effects, and Reduce Transparency in the shared waveos-kit GPU materials so every first-party surface follows these preferences."
        wrapMode: Text.WordWrap
        font.family: KitTokens.fontSans
        font.pixelSize: KitTokens.typeCaption
        color: KitTokens.textTertiary
    }
}
