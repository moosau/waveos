import QtQuick
import WaveOS.Kit

// Control Center: connectivity & quick state tiles, brightness/volume capsule
// sliders and compact Now Playing card.
Item {
    id: root

    width: 320
    implicitHeight: col.implicitHeight + 24
    height: implicitHeight

    // Swallow clicks on empty panel chrome so they don't dismiss the panel.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    }

    GlassSurface {
        anchors.fill: parent
        tier: "floating"
        radius: KitTokens.radiusPopover
        shadowEnabled: true
    }

    Column {
        id: col
        x: 12
        y: 12
        width: parent.width - 24
        spacing: 10

        Row {
            width: parent.width
            spacing: 10

            // Connectivity group
            Item {
                width: 146
                height: 128

                GlassSurface {
                    anchors.fill: parent
                    tier: "control"
                    radius: 16
                    shadowEnabled: false
                }

                Column {
                    anchors.fill: parent
                    anchors.margins: 6
                    spacing: 4

                    CCToggleTile {
                        width: parent.width
                        height: 56
                        icon: Shell.wifiEnabled ? "wifi" : "wifi-off"
                        title: "Wi-Fi"
                        subtitle: !Shell.wifiEnabled ? "Off" : (Shell.networkType === "wifi" ? (Shell.networkName || "Not connected") : "On")
                        checked: Shell.wifiEnabled
                        onToggled: (on) => Shell.setWifiEnabled(on)
                    }

                    CCToggleTile {
                        width: parent.width
                        height: 56
                        icon: "bluetooth"
                        title: "Bluetooth"
                        subtitle: Shell.bluetoothAvailable ? (Shell.bluetoothEnabled ? "On" : "Off") : "No adapter"
                        checked: Shell.bluetoothEnabled
                        available: Shell.bluetoothAvailable
                        onToggled: (on) => Shell.setBluetoothEnabled(on)
                    }
                }
            }

            // Quick state tiles
            Column {
                width: parent.width - 156
                spacing: 4

                CCToggleTile {
                    width: parent.width
                    height: 62
                    icon: "moon"
                    title: "Focus"
                    subtitle: Notifications.dnd ? "Do Not Disturb" : "Off"
                    checked: Notifications.dnd
                    onToggled: (on) => Notifications.dnd = on
                }

                CCToggleTile {
                    width: parent.width
                    height: 62
                    icon: Shell.dark ? "moon" : "sun"
                    title: "Appearance"
                    subtitle: Shell.dark ? "Dark" : "Light"
                    checked: Shell.dark
                    onToggled: (on) => Shell.dark = on
                }
            }
        }

        CCSlider {
            width: parent.width
            icon: "sun"
            value: Shell.brightness
            from: 0.15
            to: 1.0
            onMoved: (v) => Shell.brightness = v
        }

        CCSlider {
            width: parent.width
            icon: Shell.muted || Shell.volume < 0.01 ? "volume-muted" : "volume"
            value: Math.min(1.0, Shell.volume)
            from: 0.0
            to: 1.0
            onMoved: (v) => {
                Shell.volume = v;
                if (Shell.muted && v > 0.01)
                    Shell.toggleMute();
            }
        }

        // Now Playing
        GlassSurface {
            width: parent.width
            height: 66
            tier: "control"
            radius: 16
            shadowEnabled: false

            Row {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 8
                spacing: 10

                Rectangle {
                    width: 44
                    height: 44
                    radius: 11
                    anchors.verticalCenter: parent.verticalCenter
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "#5C8DFF" }
                        GradientStop { position: 1.0; color: "#B15CFF" }
                    }

                    Icon {
                        anchors.centerIn: parent
                        name: Shell.hasMedia && Shell.mediaPlaying ? "pause" : "play"
                        size: 17
                        color: "#FFFFFF"
                    }
                }

                Column {
                    width: parent.width - 44 - 10 - (mediaControls.visible ? mediaControls.width + 8 : 0)
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2

                    Text {
                        width: parent.width
                        text: Shell.hasMedia ? Shell.mediaTitle : "Nothing Playing"
                        elide: Text.ElideRight
                        font.family: KitTokens.fontSans
                        font.pixelSize: KitTokens.typeBody
                        font.weight: Font.DemiBold
                        color: Shell.hasMedia ? KitTokens.textPrimary : KitTokens.textSecondary
                    }
                    Text {
                        width: parent.width
                        text: Shell.hasMedia ? (Shell.mediaArtist || "Unknown Artist") : "No media source"
                        elide: Text.ElideRight
                        font.family: KitTokens.fontSans
                        font.pixelSize: KitTokens.typeSubheadline
                        color: KitTokens.textSecondary
                    }
                }

                Row {
                    id: mediaControls
                    visible: Shell.hasMedia
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 0

                    BarIconButton { icon: "prev"; iconSize: 12; onClicked: Shell.mediaPrevious() }
                    BarIconButton { icon: Shell.mediaPlaying ? "pause" : "play"; iconSize: 14; onClicked: Shell.mediaPlayPause() }
                    BarIconButton { icon: "next"; iconSize: 12; onClicked: Shell.mediaNext() }
                }
            }
        }
    }
}
