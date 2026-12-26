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
            title: "Output Volume"
            subtitle: "Volume of the default PipeWire audio output, shared with Control Center."

            ValueSlider {
                from: 0.0; to: 1.0; step: 0.01; decimals: 0
                value: Math.min(1.0, Backend.volume)
                suffix: "%"
                displayScale: 100
                onMoved: (v) => Backend.setVolume(v)
            }
        }

        Rectangle { width: parent.width; height: 1; color: KitTokens.borderHairline }

        SettingRow {
            title: "Mute Output"
            subtitle: "Silence the audio output without changing the volume level."

            Toggle {
                checked: Backend.muted
                onToggled: (v) => Backend.toggleMute()
            }
        }
    }

    Text {
        width: parent.width
        text: "Audio is routed through PipeWire and WirePlumber; hardware volume keys and third-party media apps share the same default sink."
        wrapMode: Text.WordWrap
        font.family: KitTokens.fontSans
        font.pixelSize: KitTokens.typeCaption
        color: KitTokens.textTertiary
    }
}
