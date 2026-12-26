import QtQuick
import WaveOS.Kit

// Menu Bar text button (WaveOS logo menu labels, app menus and clock).
Item {
    id: root

    property string label: ""
    property bool bold: false
    property bool medium: true
    property bool opened: false
    property bool isMenuLabel: true
    property color ink: KitTokens.textPrimary
    property color hoverColor: KitTokens.bgControlHover
    property color openedColor: KitTokens.accentSoft
    property color openedInk: KitTokens.accentPrimary

    signal triggered(real x)
    signal hoveredMenu(real x)

    implicitWidth: textItem.implicitWidth + 14
    implicitHeight: 22

    Rectangle {
        anchors.fill: parent
        radius: 6
        color: root.opened
            ? root.openedColor
            : (hover.hovered ? root.hoverColor : "transparent")
        Behavior on color { ColorAnimation { duration: KitTokens.motionInstant } }
    }

    Text {
        id: textItem
        anchors.centerIn: parent
        text: root.label
        font.family: KitTokens.fontSans
        font.pixelSize: KitTokens.typeBody
        font.weight: root.bold ? Font.DemiBold : (root.medium ? Font.Medium : Font.Normal)
        color: root.opened ? root.openedInk : root.ink
    }

    HoverHandler {
        id: hover
        cursorShape: Qt.PointingHandCursor
        onHoveredChanged: {
            if (hovered && root.isMenuLabel) {
                const p = root.mapToItem(null, 0, 0);
                root.hoveredMenu(p.x);
            }
        }
    }
    TapHandler {
        onTapped: {
            const p = root.mapToItem(null, 0, 0);
            root.triggered(p.x);
        }
    }
}
