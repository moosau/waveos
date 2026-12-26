import QtQuick
import org.kde.kwin as KWinComponents
import org.kde.kwin.private.effects

// One window in Overview: its picture, going from where the window is to its place
// in the spread as the view opens and back as it closes (ExpoCell). Under the pointer it has
// a blue outline and its name in a capsule under it; clicked, it comes forward.
ExpoCell {
    id: cell

    required property QtObject window
    required property int index
    property Item container
    property bool organized: false
    property bool shown: true
    property int animationDuration: 300

    signal chosen()

    // The shell's own surfaces (the menu bar, the widgets) and what the window switcher leaves
    // out are not windows to choose.
    readonly property bool chooseable: !window.skipSwitcher && !window.skipTaskbar
    shouldLayout: shown && chooseable
    partialActivationFactor: organized ? 1 : 0
    Behavior on partialActivationFactor {
        NumberAnimation { duration: cell.animationDuration; easing.type: Easing.OutCubic }
    }
    naturalX: window.x - window.output.geometry.x
    naturalY: window.y - window.output.geometry.y
    naturalWidth: window.width
    naturalHeight: window.height
    persistentKey: window.internalId
    // Room under each window for its name.
    bottomMargin: 26

    contentItem: Item {
        id: content
        parent: cell.container
        // Behind the bar and the Dock; among themselves in the windows' own order.
        z: 100 + cell.window.stackingOrder / 1000
        visible: cell.chooseable && (cell.shown || cell.partialActivationFactor < 1)
        opacity: cell.shown ? 1 : 1 - cell.partialActivationFactor

        KWinComponents.WindowThumbnail {
            id: picture
            anchors.fill: parent
            wId: cell.window.internalId
        }

        // The outline under the pointer: the accent blue, 3 wide, round the window.
        Rectangle {
            anchors.fill: parent
            anchors.margins: -4
            radius: 12
            color: "transparent"
            border.width: 3
            border.color: "#0a84ff"
            visible: hover.hovered && cell.organized
        }

        // Its name in a capsule under it.
        Rectangle {
            visible: hover.hovered && cell.organized && cell.window.caption.length > 0
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.bottom
            anchors.topMargin: 8
            width: Math.min(name.implicitWidth + 20, Math.max(120, parent.width))
            height: 22
            radius: 11
            color: Qt.rgba(1, 1, 1, 0.82)
            Text {
                id: name
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                verticalAlignment: Text.AlignVCenter
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: cell.window.caption
                color: Qt.rgba(0, 0, 0, 0.85)
                font.pixelSize: 13
            }
        }

        HoverHandler {
            id: hover
        }
        TapHandler {
            acceptedButtons: Qt.LeftButton
            onTapped: {
                KWinComponents.Workspace.activeWindow = cell.window;
                cell.chosen();
            }
        }
        // A middle click closes the window, as in KWin's own.
        TapHandler {
            acceptedButtons: Qt.MiddleButton
            onTapped: cell.window.closeWindow()
        }
    }
}
