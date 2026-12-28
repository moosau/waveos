import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSFiles

// A menu of Files's (a right click's, a toolbar button's): the design system's Menu,
// made a window of its own so that it can reach past the Files window's edges, as the
// shell's menus are, on the kit's menu glass.
//
// Its window holds clear room round the glass for the glass's shadow. The room is
// padding, not negative insets (as shell/qml/DropMenu.qml has it): Qt 6.10 takes a
// window popup's insets off its width. So a menu is opened `room` up and to the left
// of where its glass is to be (FilesWindow.popupAt, popupUnder).
Menu {
    id: menu

    // The clear room round the menu in its window, for its shadow.
    readonly property real roomLeft: Look.menuShadowSide
    readonly property real roomRight: Look.menuShadowSide
    readonly property real roomTop: Look.menuShadowTop
    readonly property real roomBottom: Look.menuShadowBottom

    popupType: T.Popup.Window
    // Files places its menus itself: Qt's own fitting into the window would move them.
    margins: -1
    // A submenu's glass starts where its parent's ends, over the two rooms between.
    overlap: roomLeft + roomRight - look.padding[1]

    // The height of its entries together: its window is made at the size the menu has
    // when it opens. Hidden entries have no height (FilesMenuItem).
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
    implicitWidth: Math.max(180, widestItem + look.padding[1] + look.padding[3]) + roomLeft + roomRight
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

    delegate: FilesMenuItem {}
}
