import QtQuick
import WaveOS.Kit
import WaveOS.FallbackShell

// Overview: blurred desktop backdrop, desktop bar for virtual
// desktops, and a grid of live window cards that activate windows on click.
Item {
    id: root

    readonly property var wins: Windows.windows || []
    readonly property int cols: wins.length <= 1 ? 1 : (wins.length <= 4 ? 2 : 3)
    readonly property int cardW: wins.length <= 1 ? 380 : (wins.length <= 4 ? 320 : 276)
    readonly property int cardH: wins.length <= 1 ? 236 : (wins.length <= 4 ? 196 : 168)

    function appInfo(w) {
        return Shell.appForWindow(w.appId || "", w.resourceName || "");
    }
    function desktopName(w) {
        const ids = w.desktops || [];
        const desktops = Windows.desktops || [];
        for (let i = 0; i < desktops.length; ++i)
            if (ids.indexOf(desktops[i].id) !== -1)
                return desktops[i].name;
        return "";
    }
    function activate(w) {
        const ids = w.desktops || [];
        if (ids.length > 0 && ids.indexOf(Windows.activeDesktopId) === -1) {
            Windows.activateDesktop(ids[0]);
        }
        Windows.activateWindow(w.uuid);
        ShellState.closePanels();
    }

    // Swallow clicks on empty panel chrome so they don't dismiss the panel.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    }

    // Desktops bar
    Item {
        id: spacesBar
        anchors.horizontalCenter: parent.horizontalCenter
        y: 42
        width: spacesRow.implicitWidth + 16
        height: 44

        GlassSurface {
            anchors.fill: parent
            tier: "floating"
            radius: 16
            shadowEnabled: true
        }

        Row {
            id: spacesRow
            anchors.centerIn: parent
            spacing: 6

            Repeater {
                model: Windows.desktops

                delegate: Rectangle {
                    id: spaceChip
                    required property var modelData

                    width: Math.max(96, spaceText.implicitWidth + 28)
                    height: 30
                    radius: 9
                    color: modelData.active
                        ? KitTokens.accentPrimary
                        : (spaceMouse.containsMouse ? KitTokens.bgControlActive : KitTokens.bgControl)
                    border.width: modelData.active ? 0 : 1
                    border.color: KitTokens.borderHairline

                    Behavior on color { ColorAnimation { duration: KitTokens.motionInstant } }

                    Text {
                        id: spaceText
                        anchors.centerIn: parent
                        width: Math.min(implicitWidth, spaceChip.width - 16)
                        text: spaceChip.modelData.name || "Desktop"
                        elide: Text.ElideRight
                        horizontalAlignment: Text.AlignHCenter
                        font.family: KitTokens.fontSans
                        font.pixelSize: KitTokens.typeBody
                        font.weight: spaceChip.modelData.active ? Font.DemiBold : Font.Medium
                        color: spaceChip.modelData.active ? "#FFFFFF" : KitTokens.textPrimary
                    }

                    MouseArea {
                        id: spaceMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Windows.activateDesktop(spaceChip.modelData.id)
                    }
                }
            }

            // Add Space
            Rectangle {
                width: 30
                height: 30
                radius: 9
                color: addMouse.containsMouse ? KitTokens.bgControlActive : KitTokens.bgControl
                border.width: 1
                border.color: KitTokens.borderHairline

                Icon {
                    anchors.centerIn: parent
                    name: "plus"
                    size: 13
                    color: KitTokens.textPrimary
                }
                MouseArea {
                    id: addMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Windows.addDesktop()
                }
            }
        }
    }

    // Window cards grid
    Grid {
        id: cardsGrid
        visible: root.wins.length > 0
        anchors.centerIn: parent
        anchors.verticalCenterOffset: 26
        columns: root.cols
        spacing: 22

        Repeater {
            model: root.wins

            delegate: Item {
                id: card
                required property var modelData

                readonly property var app: root.appInfo(card.modelData)
                readonly property bool isFocused: card.modelData.active
                readonly property string spaceName: root.desktopName(card.modelData)

                width: root.cardW
                height: root.cardH
                scale: cardMouse.containsMouse ? 1.025 : 1.0

                Behavior on scale {
                    NumberAnimation {
                        duration: KitTokens.motionControl
                        easing.type: Easing.OutCubic
                    }
                }

                GlassSurface {
                    anchors.fill: parent
                    tier: "sidebar"
                    radius: 15
                    shadowEnabled: true
                }

                // Focus / hover ring
                Rectangle {
                    anchors.fill: parent
                    radius: 15
                    color: "transparent"
                    border.width: card.isFocused ? 2 : 1.5
                    border.color: card.isFocused ? KitTokens.accentPrimary : KitTokens.accentPrimary
                    opacity: card.isFocused ? 1.0 : (cardMouse.containsMouse ? 0.85 : 0.0)
                    Behavior on opacity { NumberAnimation { duration: KitTokens.motionInstant } }
                }

                Column {
                    anchors.centerIn: parent
                    width: parent.width - 32
                    spacing: 6

                    Image {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.min(64, root.cardH * 0.34)
                        height: width
                        sourceSize.width: 140
                        sourceSize.height: 140
                        source: "image://waveos/" + ((card.app && card.app.icon) ? card.app.icon : "application-x-executable")
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        asynchronous: true
                    }

                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: card.modelData.title || (card.app ? card.app.name : "Window")
                        elide: Text.ElideRight
                        font.family: KitTokens.fontSans
                        font.pixelSize: KitTokens.typeBody
                        font.weight: Font.DemiBold
                        color: KitTokens.textPrimary
                    }

                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: (card.app ? card.app.name : "Application")
                              + (card.spaceName ? "  •  " + card.spaceName : "")
                              + (card.modelData.minimized ? "  •  Minimized" : "")
                        elide: Text.ElideRight
                        font.family: KitTokens.fontSans
                        font.pixelSize: KitTokens.typeSubheadline
                        color: KitTokens.textSecondary
                    }
                }

                // Small close pill in the top-left corner
                Item {
                    z: 2
                    x: 10
                    y: 10
                    width: 20
                    height: 20
                    opacity: cardMouse.containsMouse ? 1.0 : 0.0
                    Behavior on opacity { NumberAnimation { duration: KitTokens.motionInstant } }

                    Rectangle {
                        anchors.fill: parent
                        radius: 10
                        color: closeMouse.containsMouse ? KitTokens.statusDanger : KitTokens.bgControlActive
                    }
                    Icon {
                        anchors.centerIn: parent
                        name: "close"
                        size: 8
                        color: "#FFFFFF"
                    }
                    MouseArea {
                        id: closeMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Windows.closeWindow(card.modelData.uuid)
                    }
                }

                MouseArea {
                    id: cardMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.activate(card.modelData)
                }
            }
        }
    }

    // Empty state
    Column {
        visible: root.wins.length === 0
        anchors.centerIn: parent
        anchors.verticalCenterOffset: 20
        spacing: 10

        Icon {
            anchors.horizontalCenter: parent.horizontalCenter
            name: "apps"
            size: 40
            color: KitTokens.dark ? Qt.rgba(1, 1, 1, 0.55) : Qt.rgba(0.2, 0.2, 0.24, 0.45)
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "No Open Windows"
            font.family: KitTokens.fontSans
            font.pixelSize: 22
            font.weight: Font.DemiBold
            color: KitTokens.dark ? "rgba(255,255,255,0.9)" : "rgba(29,29,31,0.85)"
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Launch apps from the Dock or press ⌘Space for Search"
            font.family: KitTokens.fontSans
            font.pixelSize: KitTokens.typeBody
            color: KitTokens.dark ? Qt.rgba(1, 1, 1, 0.62) : Qt.rgba(29/255, 29/255, 31/255, 0.62)
        }
    }

    // Footer hint
    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 124
        text: "Esc to exit Overview"
        font.family: KitTokens.fontSans
        font.pixelSize: KitTokens.typeSubheadline
        color: KitTokens.dark ? Qt.rgba(1, 1, 1, 0.55) : Qt.rgba(29/255, 29/255, 31/255, 0.55)
    }
}
