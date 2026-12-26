import QtQuick
import WaveOS.Kit

Column {
    id: root
    width: parent ? parent.width : 680
    spacing: 16

    property bool confirmReset: false
    property bool resetDone: false

    readonly property var infoRows: {
        const i = Backend.systemInfo || {};
        const list = [
            { label: "Operating System", value: i.os || "" },
            { label: "Kernel", value: i.kernel || "" },
            { label: "Computer Name", value: i.hostname || "" },
            { label: "User", value: i.user || "" },
            { label: "Session", value: i.session || "" },
            { label: "Compositor", value: i.kwin ? ("KWin " + i.kwin) : "" },
            { label: "Qt", value: i.qt || "" },
            { label: "Processor", value: i.cpu || "" },
            { label: "Memory", value: i.memory || "" }
        ];
        return list.filter(r => r.value && r.value.length > 0);
    }

    GroupedCard {
        width: parent.width
        padding: 14

        Text {
            text: "About This WaveOS"
            font.family: KitTokens.fontSans
            font.pixelSize: KitTokens.typeHeadline
            font.weight: Font.DemiBold
            color: KitTokens.textPrimary
        }

        Repeater {
            model: root.infoRows

            delegate: Column {
                id: infoDelegate
                required property var modelData
                required property int index
                width: parent.width
                spacing: 12

                SettingRow {
                    width: parent.width
                    title: infoDelegate.modelData.label
                    Text {
                        width: 310
                        horizontalAlignment: Text.AlignRight
                        text: infoDelegate.modelData.value
                        elide: Text.ElideRight
                        font.family: KitTokens.fontSans
                        font.pixelSize: KitTokens.typeSubheadline
                        color: KitTokens.textPrimary
                    }
                }
                Rectangle {
                    visible: infoDelegate.index < root.infoRows.length - 1
                    width: parent.width
                    height: 1
                    color: KitTokens.borderHairline
                }
            }
        }
    }

    GroupedCard {
        width: parent.width
        padding: 14

        Text {
            text: "Reset"
            font.family: KitTokens.fontSans
            font.pixelSize: KitTokens.typeHeadline
            font.weight: Font.DemiBold
            color: KitTokens.textPrimary
        }
        Text {
            width: parent.width
            text: "Restore every WaveOS preference (appearance, wallpaper, Dock, Menu Bar, notifications) to its default. Installed apps and personal files are not touched."
            wrapMode: Text.WordWrap
            font.family: KitTokens.fontSans
            font.pixelSize: KitTokens.typeSubheadline
            color: KitTokens.textSecondary
        }
        Row {
            spacing: 10

            Button {
                text: root.confirmReset ? "Click Again to Confirm" : "Reset All Settings"
                variant: "destructive"
                onClicked: {
                    if (root.confirmReset) {
                        Prefs.reset();
                        root.confirmReset = false;
                        root.resetDone = true;
                        resetDoneTimer.restart();
                    } else {
                        root.confirmReset = true;
                        resetDoneTimer.restart();
                    }
                }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: root.resetDone
                text: "All settings restored to defaults."
                font.family: KitTokens.fontSans
                font.pixelSize: KitTokens.typeSubheadline
                color: KitTokens.statusSuccess
            }
        }
    }

    Timer {
        id: resetDoneTimer
        interval: 4000
        onTriggered: {
            root.confirmReset = false;
            root.resetDone = false;
        }
    }
}
