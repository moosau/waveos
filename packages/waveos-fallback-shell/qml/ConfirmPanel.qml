import QtQuick
import WaveOS.Kit
import WaveOS.FallbackShell

// Confirmation sheet for Restart, Shut Down and Log Out from the WaveOS Menu.
Item {
    id: root

    width: 380

    readonly property string kind: ShellState.confirmKind
    readonly property string title: kind === "shutdown" ? "Shut down your computer?"
        : (kind === "logout" ? "Log out of WaveOS?" : "Restart your computer?")
    readonly property string bodyText: kind === "shutdown"
        ? "All open applications will close and the computer will turn off."
        : (kind === "logout" ? "All open applications will close and you will return to the login screen."
                             : "All open applications will close and the desktop session will restart.")
    readonly property string confirmLabel: kind === "shutdown" ? "Shut Down"
        : (kind === "logout" ? "Log Out" : "Restart")
    readonly property string confirmIcon: kind === "shutdown" ? "power"
        : (kind === "logout" ? "logout" : "restart")

    implicitHeight: col.implicitHeight + 44
    height: implicitHeight

    function confirm() {
        const k = root.kind;
        ShellState.closePanels();
        if (k === "restart")
            Shell.restartSystem();
        else if (k === "shutdown")
            Shell.powerOffSystem();
        else if (k === "logout")
            Shell.logOut();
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
        x: 22
        y: 22
        width: parent.width - 44
        spacing: 12

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 54
            height: 54
            radius: 27
            color: KitTokens.bgControlActive

            Icon {
                anchors.centerIn: parent
                name: root.confirmIcon
                size: 24
                color: KitTokens.textPrimary
            }
        }

        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: root.title
            font.family: KitTokens.fontSans
            font.pixelSize: 17
            font.weight: Font.DemiBold
            color: KitTokens.textPrimary
        }

        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: root.bodyText
            font.family: KitTokens.fontSans
            font.pixelSize: KitTokens.typeBody
            color: KitTokens.textSecondary
        }

        Item { width: 1; height: 4 }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 10

            Button {
                text: "Cancel"
                variant: "secondary"
                onClicked: ShellState.cancelSubPanel()
            }
            Button {
                text: root.confirmLabel
                variant: "destructive"
                onClicked: root.confirm()
            }
        }
    }
}
