import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSPreview

// A menu of Preview's (the sidebar button's, Share's, a page's right click): the design
// system's Menu, made a window of its own so that it can reach past the window's edges, on
// the kit's menu glass, as Files's menus are (files/qml/FilesMenu.qml). Its window holds
// clear room round the glass for the glass's shadow, so a menu is opened `room` up and to
// the left of where its glass is to be (popupUnder).
Menu {
    id: menu

    readonly property real roomLeft: Look.menuShadowSide
    readonly property real roomRight: Look.menuShadowSide
    readonly property real roomTop: Look.menuShadowTop
    readonly property real roomBottom: Look.menuShadowBottom

    popupType: T.Popup.Window
    margins: -1
    overlap: roomLeft + roomRight - look.padding[1]

    readonly property real tall: {
        let sum = 0;
        for (let i = 0; i < menu.count; i++) {
            const entry = menu.itemAt(i);
            if (entry)
                sum += entry.height;
        }
        return sum;
    }
    topPadding: look.padding[0] + roomTop
    bottomPadding: look.padding[2] + roomBottom
    leftPadding: look.padding[3] + roomLeft
    rightPadding: look.padding[1] + roomRight
    implicitWidth: Math.max(150, widestItem + look.padding[1] + look.padding[3]) + roomLeft + roomRight
    implicitHeight: tall + look.padding[0] + look.padding[2] + roomTop + roomBottom

    // Opens with its glass's top left corner at (x, y) of `item`.
    function popupUnder(item, x, y) {
        popup(item, x - roomLeft, y - roomTop);
    }

    background: Item {
        MenuBackground {
            anchors.fill: parent
            anchors.leftMargin: menu.roomLeft
            anchors.rightMargin: menu.roomRight
            anchors.topMargin: menu.roomTop
            anchors.bottomMargin: menu.roomBottom
            dark: menu.dark
            maskInput: true
        }
    }

    delegate: MenuItem {}
}
