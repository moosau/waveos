pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design

// A menu: the kit's Menu, a column of MenuItems, MenuSeparators and MenuHeaders on its
// glass (MenuBackground). It is Qt's Menu, so it opens as a popup (`popup()`, `open()`),
// takes Actions as well as items, opens submenus (a Menu inside a Menu) and is worked
// with the keys.
//
//     Menu {
//         id: menu
//         MenuItem { text: "Undo"; shortcut: "⌃Z" }
//         MenuSeparator {}
//         MenuHeader { text: "Sort By" }
//         MenuItem { text: "Name"; checkable: true; checked: true }
//         Menu { title: "Find" ... }
//     }
//     PushButton { onClicked: menu.popup() }
T.Menu {
    id: control

    property int controlSize: Design.Medium
    property bool dark: Tokens.dark
    // The kit's "Menu has Selection": a column for checkmarks at the start of every row,
    // so that rows that can be checked line up with those that cannot. On when any of the
    // menu's items can be checked.
    property bool hasCheckColumn: {
        for (let i = 0; i < count; ++i) {
            const item = itemAt(i);
            if (item && item.checkable) {
                return true;
            }
        }
        return false;
    }
    // A column for symbols (icon.source) before every label, on when any item has one.
    property bool hasSymbolColumn: {
        for (let i = 0; i < count; ++i) {
            const item = itemAt(i);
            if (item && item.icon && item.icon.source.toString() !== "") {
                return true;
            }
        }
        return false;
    }

    readonly property var look: Tokens.menuLooks
    // The widest row: the menu is as wide as it.
    readonly property real widestItem: {
        let widest = 0;
        for (let i = 0; i < count; ++i) {
            const item = itemAt(i);
            if (item) {
                widest = Math.max(widest, item.implicitWidth);
            }
        }
        return widest;
    }

    // The menu's rows take its appearance and size: those given as children as well as
    // those its delegate makes.
    function pass() {
        for (let i = 0; i < count; ++i) {
            const item = itemAt(i);
            if (item && item.dark !== undefined) {
                item.dark = control.dark;
            }
            if (item && item.controlSize !== undefined) {
                item.controlSize = control.controlSize;
            }
        }
    }

    // Opened, nothing is highlighted until the pointer moves in the menu or a key is
    // pressed, as in WaveOS. Qt highlights a row on its own as a menu opens in a window of
    // its own: it hands the new window a hover where it last knew the pointer to be, which
    // can be on a row while the pointer is really over the menu bar (seen in the VM: the
    // first row lit on the first open after Notification Center or an app had the focus,
    // its hover arriving with the menu and never taken back, as the pointer never really
    // came or went), and it gives a row the keys' focus when the window manager makes the
    // window active, which can be a moment after the menu has opened. So until the menu
    // is woken, any row Qt makes current is let go again; the pointer moving in the menu
    // or a key wakes it, and the row under the pointer is then highlighted.
    property bool woken: false
    onAboutToShow: control.woken = false
    onOpened: if (!control.woken) control.currentIndex = -1
    onCurrentIndexChanged: {
        if (control.woken || control.currentIndex < 0) {
            return;
        }
        const row = control.itemAt(control.currentIndex);
        control.currentIndex = -1;
        if (row && row.highlighted !== undefined) {
            row.highlighted = false;
        }
        // The row was given the keys' focus too: it goes back to the list, which holds the
        // keys (contentItem), or Space would choose the row that is not lit.
        Qt.callLater(() => {
            if (!control.woken && control.contentItem) {
                control.contentItem.forceActiveFocus();
            }
        });
    }
    function wake() {
        if (control.woken) {
            return;
        }
        control.woken = true;
        for (let i = 0; i < control.count; ++i) {
            const item = control.itemAt(i);
            if (item instanceof T.MenuItem && item.hovered && item.enabled) {
                control.currentIndex = i;
                return;
            }
        }
    }

    onCountChanged: pass()
    onDarkChanged: pass()
    onControlSizeChanged: pass()
    Component.onCompleted: pass()

    implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset,
                            widestItem + leftPadding + rightPadding)
    implicitHeight: Math.max(implicitBackgroundHeight + topInset + bottomInset,
                             contentHeight + topPadding + bottomPadding)
    topPadding: look.padding[0]
    rightPadding: look.padding[1]
    bottomPadding: look.padding[2]
    leftPadding: look.padding[3]
    margins: 0
    overlap: look.padding[0]
    transformOrigin: Item.Top

    // WaveOS motion: the menu fades and unfolds a hair from its top edge, OutCubic.
    enter: Transition {
        ParallelAnimation {
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Motion.control; easing.type: Motion.outCubic }
            NumberAnimation { property: "scale"; from: 0.98; to: 1; duration: Motion.control; easing.type: Motion.outCubic }
        }
    }
    exit: Transition {
        NumberAnimation { property: "opacity"; from: 1; to: 0; duration: Motion.instant; easing.type: Motion.outCubic }
    }

    delegate: MenuItem {
        controlSize: control.controlSize
        dark: control.dark
    }

    contentItem: ListView {
        implicitHeight: contentHeight
        model: control.contentModel
        interactive: Window.window ? contentHeight + control.topPadding + control.bottomPadding > control.height : false
        // Cut off only when it scrolls: the rows' highlight reaches past the list into the
        // menu's margin (MenuItem's insets), and clipping would square off its corners.
        clip: interactive
        currentIndex: control.currentIndex
        boundsBehavior: Flickable.StopAtBounds

        // The keys, here rather than on the rows: the rows never take the focus (see
        // MenuItem), so the list holds it, and moves the highlight as WaveOS does, over
        // rows that can be chosen only.
        focus: true
        Keys.onUpPressed: control.step(-1)
        Keys.onDownPressed: control.step(1)
        Keys.onReturnPressed: control.chooseCurrent()
        Keys.onEnterPressed: control.chooseCurrent()
        Keys.onSpacePressed: control.chooseCurrent()
        Keys.onRightPressed: {
            const item = control.itemAt(control.currentIndex);
            if (item && item.subMenu) {
                item.click();
                // Opened by a key, the submenu's first row is lit, as in WaveOS.
                if (item.subMenu.step) {
                    item.subMenu.step(1);
                }
            }
        }

        // The pointer moving in the menu wakes it (above). The hover Qt hands a new menu
        // window comes once, where the pointer was last known; a second place is the
        // pointer really moving.
        HoverHandler {
            id: pointer
            property point first: Qt.point(NaN, NaN)
            readonly property point at: pointer.point.scenePosition
            onHoveredChanged: if (!pointer.hovered) pointer.first = Qt.point(NaN, NaN)
            onAtChanged: {
                if (!pointer.hovered || control.woken) {
                    return;
                }
                if (isNaN(pointer.first.x)) {
                    pointer.first = pointer.at;
                } else if (pointer.at.x !== pointer.first.x || pointer.at.y !== pointer.first.y) {
                    control.wake();
                }
            }
        }
        Connections {
            target: control
            function onAboutToShow() {
                pointer.first = Qt.point(NaN, NaN);
            }
        }
        // A submenu hangs off its row, which is its parent.
        Keys.onLeftPressed: {
            if (control.parent instanceof T.MenuItem) {
                control.dismiss();
            }
        }
    }

    // The row the highlight moves to from the one it is on, `by` rows down (up if less
    // than none), passing over separators, headers and rows that cannot be chosen.
    function step(by) {
        control.woken = true;
        const n = control.count;
        let i = control.currentIndex;
        for (let tries = 0; tries < n; ++tries) {
            i = i < 0 ? (by > 0 ? 0 : n - 1) : (i + by + n) % n;
            const item = control.itemAt(i);
            if (item instanceof T.MenuItem && item.enabled && item.visible !== false && item.height > 0) {
                control.currentIndex = i;
                return;
            }
        }
    }
    function chooseCurrent() {
        const item = control.itemAt(control.currentIndex);
        if (item instanceof T.MenuItem && item.enabled) {
            item.click();
        }
    }

    background: MenuBackground {
        dark: control.dark
        // Over its window's content: inside the window, or in a popup window of its own
        // that the window manager does not blur behind (measured in the VM: the text under
        // a Settings pop-up's menu showed sharp through it in Dark).
        overWindow: true
    }
}
