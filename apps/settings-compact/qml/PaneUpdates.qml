import QtQuick
import WaveOS.Kit

Column {
    id: root
    width: parent ? parent.width : 680
    spacing: 16

    GroupedCard {
        width: parent.width
        padding: 14

        Row {
            width: parent.width
            spacing: 12

            Column {
                width: parent.width - checkBtn.width - 12
                spacing: 3
                Text {
                    text: "System Packages (APT)"
                    font.family: KitTokens.fontSans
                    font.pixelSize: KitTokens.typeHeadline
                    font.weight: Font.DemiBold
                    color: KitTokens.textPrimary
                }
                Text {
                    width: parent.width
                    text: Backend.updatesText.length > 0
                        ? Backend.updatesText
                        : "Check the Ubuntu / WaveOS APT repositories for available package updates."
                    wrapMode: Text.WordWrap
                    font.family: KitTokens.fontSans
                    font.pixelSize: KitTokens.typeSubheadline
                    color: KitTokens.textSecondary
                }
            }

            Button {
                id: checkBtn
                anchors.verticalCenter: parent.verticalCenter
                text: Backend.updatesChecking ? "Checking…" : "Check for Updates"
                variant: "prominent"
                enabled: !Backend.updatesChecking
                onClicked: Backend.checkUpdates()
            }
        }

        Column {
            visible: Backend.updatesList.length > 0
            width: parent.width
            spacing: 6

            Rectangle { width: parent.width; height: 1; color: KitTokens.borderHairline }

            Repeater {
                model: Backend.updatesList
                delegate: Row {
                    required property var modelData
                    width: parent.width
                    spacing: 10
                    Text {
                        width: 170
                        text: modelData.name
                        elide: Text.ElideRight
                        font.family: KitTokens.fontMono
                        font.pixelSize: KitTokens.typeSubheadline
                        font.weight: Font.Medium
                        color: KitTokens.textPrimary
                    }
                    Text {
                        width: parent.width - 180
                        text: modelData.detail
                        elide: Text.ElideRight
                        font.family: KitTokens.fontSans
                        font.pixelSize: KitTokens.typeSubheadline
                        color: KitTokens.textSecondary
                    }
                }
            }
            Text {
                visible: Backend.updatesCount > 0
                text: Backend.updatesCount + " update(s) shown. Apply them from a terminal or the upcoming WaveOS Store."
                font.family: KitTokens.fontSans
                font.pixelSize: KitTokens.typeCaption
                color: KitTokens.textTertiary
            }
        }
    }

    GroupedCard {
        width: parent.width
        padding: 14

        Text {
            text: "Update Channels"
            font.family: KitTokens.fontSans
            font.pixelSize: KitTokens.typeHeadline
            font.weight: Font.DemiBold
            color: KitTokens.textPrimary
        }

        SettingRow {
            title: "WaveOS Packages"
            subtitle: "Shell, design system and first-party apps update independently through APT — no reboot or new ISO."
            Text { text: "APT"; font.family: KitTokens.fontSans; font.pixelSize: KitTokens.typeSubheadline; font.weight: Font.Medium; color: KitTokens.textSecondary }
        }
        Rectangle { width: parent.width; height: 1; color: KitTokens.borderHairline }
        SettingRow {
            title: "User Apps"
            subtitle: "Flatpak applications update individually from Flathub and WaveOS remotes, with no session restart."
            Text { text: "Flatpak"; font.family: KitTokens.fontSans; font.pixelSize: KitTokens.typeSubheadline; font.weight: Font.Medium; color: KitTokens.textSecondary }
        }
        Rectangle { width: parent.width; height: 1; color: KitTokens.borderHairline }
        SettingRow {
            title: "Base OS"
            subtitle: "Kernel, drivers and core Ubuntu packages follow the standard security update path; an explicit restart is scheduled when required."
            Text { text: "Ubuntu"; font.family: KitTokens.fontSans; font.pixelSize: KitTokens.typeSubheadline; font.weight: Font.Medium; color: KitTokens.textSecondary }
        }
    }
}
