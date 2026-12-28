import QtQuick
import WaveOS.Kit
import WaveOS.FallbackShell

// Launchpad-style full-screen application grid over the compositor-blurred
// desktop. Every installed application from waveos-fallback-shell's desktop registry
// appears with its icon and launches on click.
Item {
    id: root

    focus: true

    readonly property var allApps: Shell.apps || []
    property real pageY: 0

    // Swallow clicks on the panel chrome so they don't dismiss the grid;
    // clicks on the empty backdrop are handled by the Overlay's MouseArea.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    }

    Rectangle {
        anchors.fill: parent
        color: "#000000"
        opacity: 0.18
    }

    Column {
        anchors.top: parent.top
        anchors.topMargin: 56
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 4

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Applications"
            font.family: KitTokens.fontSans
            font.pixelSize: 24
            font.weight: Font.Bold
            color: "#FFFFFF"
            style: Text.Raised
            styleColor: "#40000000"
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDateTime(new Date(), "dddd, MMMM d  •  h:mm AP")
            font.family: KitTokens.fontSans
            font.pixelSize: 12
            color: Qt.rgba(1, 1, 1, 0.78)
        }
    }

    Flickable {
        anchors.top: parent.top
        anchors.topMargin: 132
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 36
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(parent.width - 80, 1000)
        contentHeight: appsGrid.implicitHeight
        contentWidth: width
        clip: true
        interactive: contentHeight > height
        boundsBehavior: Flickable.StopAtBounds

        Grid {
            id: appsGrid
            width: parent.width
            columns: 6
            spacing: 14

            Repeater {
                model: root.allApps

                delegate: Item {
                    id: appCell
                    required property var modelData
                    required property int index

                    width: (appsGrid.width - appsGrid.spacing * (appsGrid.columns - 1)) / appsGrid.columns
                    height: 128

                    scale: cellMouse.containsMouse ? 1.05 : 1.0
                    Behavior on scale {
                        NumberAnimation { duration: KitTokens.motionControl; easing.type: Easing.OutCubic }
                    }

                    Column {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        anchors.topMargin: 8
                        spacing: 8

                        Image {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 80
                            height: 80
                            sourceSize.width: 160
                            sourceSize.height: 160
                            source: "image://waveos/" + (appCell.modelData.icon || "application-x-executable")
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            asynchronous: true
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: appCell.width - 10
                            horizontalAlignment: Text.AlignHCenter
                            text: appCell.modelData.name || ""
                            elide: Text.ElideRight
                            font.family: KitTokens.fontSans
                            font.pixelSize: 12
                            font.weight: Font.Medium
                            color: "#FFFFFF"
                            style: Text.Raised
                            styleColor: "#66000000"
                        }
                    }

                    MouseArea {
                        id: cellMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            Shell.launchApp(appCell.modelData.id);
                            ShellState.closePanels();
                        }
                    }
                }
            }
        }
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 12
        text: "Press Esc to close  •  " + root.allApps.length + " applications"
        font.family: KitTokens.fontSans
        font.pixelSize: 12
        color: Qt.rgba(1, 1, 1, 0.7)
    }
}
