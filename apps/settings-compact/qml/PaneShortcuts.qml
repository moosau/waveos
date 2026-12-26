import QtQuick
import WaveOS.Kit

Column {
    id: root
    width: parent ? parent.width : 680
    spacing: 16

    readonly property var shortcuts: [
        { title: "Search", keys: "⌘ Space", desc: "Unified search for apps, settings, files, actions and calculations." },
        { title: "Overview", keys: "⌘ ↑", desc: "Show all open windows and desktops for switching." },
        { title: "Control Center", keys: "⌘ C", desc: "Open connectivity, appearance, Focus, brightness and volume controls." }
    ]

    GroupedCard {
        width: parent.width
        padding: 14

        Repeater {
            model: root.shortcuts

            delegate: Column {
                id: scDelegate
                required property var modelData
                required property int index
                width: parent.width
                spacing: 12

                SettingRow {
                    width: parent.width
                    title: scDelegate.modelData.title
                    subtitle: scDelegate.modelData.desc
                    Rectangle {
                        width: keyText.implicitWidth + 18
                        height: 24
                        radius: 6
                        color: KitTokens.bgControl
                        border.width: 1
                        border.color: KitTokens.borderHairline
                        Text {
                            id: keyText
                            anchors.centerIn: parent
                            text: scDelegate.modelData.keys
                            font.family: KitTokens.fontSans
                            font.pixelSize: KitTokens.typeSubheadline
                            font.weight: Font.Medium
                            color: KitTokens.textPrimary
                        }
                    }
                }
                Rectangle {
                    visible: scDelegate.index < root.shortcuts.length - 1
                    width: parent.width
                    height: 1
                    color: KitTokens.borderHairline
                }
            }
        }
    }

    Text {
        width: parent.width
        text: "Global shortcuts are registered with KWin through the waveos-fallback-shortcuts script and call the shell over D-Bus (org.waveos.FallbackShell)."
        wrapMode: Text.WordWrap
        font.family: KitTokens.fontSans
        font.pixelSize: KitTokens.typeCaption
        color: KitTokens.textTertiary
    }
}
