import QtQuick
import WaveOS.Kit
import WaveOS.FallbackShell

// About This WaveOS sheet: identity plus live system/hardware summary.
Item {
    id: root

    width: 440
    property var info: ({})
    readonly property var rows: buildRows()
    implicitHeight: col.implicitHeight + 48
    height: implicitHeight

    onVisibleChanged: {
        if (visible)
            info = Shell.systemInfo();
    }

    function buildRows() {
        const i = root.info || {};
        const list = [
            { label: "Operating System", value: i.os || "" },
            { label: "Kernel", value: i.kernel || "" },
            { label: "Session", value: i.session || "" },
            { label: "Compositor", value: i.kwin ? ("KWin " + i.kwin) : "" },
            { label: "Qt", value: i.qt || "" },
            { label: "Processor", value: i.cpu || "" },
            { label: "Memory", value: i.memory || "" }
        ];
        return list.filter(r => r.value && r.value.length > 0);
    }

    // Swallow clicks on empty panel chrome so they don't dismiss the panel.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    }

    GlassSurface {
        anchors.fill: parent
        tier: "floating"
        radius: 20
        shadowEnabled: true
    }

    Column {
        id: col
        x: 24
        y: 24
        width: parent.width - 48
        spacing: 10

        Image {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 76
            height: 76
            sourceSize.width: 152
            sourceSize.height: 152
            source: "image://waveos/waveos-gallery"
            fillMode: Image.PreserveAspectFit
            smooth: true
        }

        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: ShellState.aboutTitle || "WaveOS"
            font.family: KitTokens.fontSans
            font.pixelSize: 22
            font.weight: Font.Bold
            color: KitTokens.textPrimary
            elide: Text.ElideRight
        }

        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: (ShellState.aboutSubtitle && ShellState.aboutSubtitle.length > 0)
                ? ShellState.aboutSubtitle : "WaveOS 0.10.0"
            font.family: KitTokens.fontSans
            font.pixelSize: 13
            color: KitTokens.textSecondary
        }

        Rectangle {
            width: parent.width
            height: 1
            color: KitTokens.borderHairline
        }

        Column {
            width: parent.width
            spacing: 5

            Repeater {
                model: root.rows

                delegate: Row {
                    id: infoRow
                    required property var modelData
                    width: parent.width
                    spacing: 10

                    Text {
                        width: 118
                        text: infoRow.modelData.label
                        font.family: KitTokens.fontSans
                        font.pixelSize: KitTokens.typeSubheadline
                        font.weight: Font.Medium
                        color: KitTokens.textSecondary
                    }
                    Text {
                        width: parent.width - 128
                        horizontalAlignment: Text.AlignRight
                        text: infoRow.modelData.value
                        elide: Text.ElideRight
                        font.family: KitTokens.fontSans
                        font.pixelSize: KitTokens.typeSubheadline
                        color: KitTokens.textPrimary
                    }
                }
            }
        }

        Item { width: 1; height: 2 }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 10

            Button {
                text: "System Settings"
                variant: "prominent"
                onClicked: {
                    Shell.launchApp("waveos.settings");
                    ShellState.closePanels();
                }
            }
            Button {
                text: "Close"
                variant: "secondary"
                onClicked: ShellState.cancelSubPanel()
            }
        }
    }
}
