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
            title: "Wi-Fi"
            subtitle: Backend.wifiEnabled
                ? (Backend.networkType === "wifi"
                    ? "Connected to " + (Backend.networkName || "a wireless network")
                    : "Wi-Fi radio on" + (Backend.networkName.length > 0 ? "  •  Active: " + Backend.networkName : ""))
                : "Wi-Fi radio off"
            Toggle {
                checked: Backend.wifiEnabled
                onToggled: (v) => Backend.setWifiEnabled(v)
            }
        }

        Rectangle { width: parent.width; height: 1; color: KitTokens.borderHairline }

        SettingRow {
            title: "Active Connection"
            subtitle: Backend.networkName.length > 0
                ? Backend.networkName + " (" + (Backend.networkType === "wifi" ? "Wi-Fi" : "Ethernet") + ")"
                : "Not connected"
            Text {
                text: Backend.networkType === "wifi" ? "Wi-Fi" : (Backend.networkType === "ethernet" ? "Ethernet" : "Offline")
                font.family: KitTokens.fontSans
                font.pixelSize: KitTokens.typeSubheadline
                font.weight: Font.Medium
                color: KitTokens.textSecondary
            }
        }
    }

    GroupedCard {
        width: parent.width
        padding: 14

        SettingRow {
            title: "Bluetooth"
            subtitle: !Backend.bluetoothAvailable
                ? "No Bluetooth adapter was detected on this machine."
                : (Backend.bluetoothEnabled ? "Bluetooth radio on" : "Bluetooth radio off")
            opacity: Backend.bluetoothAvailable ? 1.0 : 0.6
            Toggle {
                enabled: Backend.bluetoothAvailable
                checked: Backend.bluetoothEnabled
                onToggled: (v) => Backend.setBluetoothEnabled(v)
            }
        }
    }

    Text {
        width: parent.width
        text: "NetworkManager manages Wi-Fi and wired connections; BlueZ manages Bluetooth adapters. State refreshes automatically every two seconds."
        wrapMode: Text.WordWrap
        font.family: KitTokens.fontSans
        font.pixelSize: KitTokens.typeCaption
        color: KitTokens.textTertiary
    }
}
