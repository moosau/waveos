import QtQuick
import QtQuick.Templates as T
import WaveOS.Design as D
import WaveOSShell

// A menu of the shell's: the design system's Menu (its rows, padding and looks), made a
// window of its own so it can reach past the menu bar, and laid on the shell's glass.
//
// It is there at once when opened. When an entry is chosen the entry blinks once and the
// menu then fades away; a menu left for the next one along the bar goes at once, as does
// one closed by a press outside it or by Escape. The
// design's Menu has neither: the blink is DropMenuItem's, the fade is here.
D.Menu {
    id: menu

    // Go at once, without fading: set by the bar when it opens another menu in its place.
    property bool swift: false
    // An entry of this menu, or of a menu under it, was chosen: wait for its blink.
    property bool chose: false
    // The menu this one hangs off, if it is a further menu of an entry.
    readonly property var above: menu.parent instanceof T.MenuItem ? menu.parent.menu : null
    readonly property bool hasty: menu.swift || (menu.above ? menu.above.hasty === true : false)

    // As an app's menus are on the design: a symbol only on the entries that have one, and the
    // others where they would be in a menu with none (DropMenuItem). Not set, as in the
    // the menu, every entry makes room for a symbol once one has one.
    property bool perRowSymbols: false

    popupType: T.Popup.Window
    // As wide as its widest entry asks for, and never narrower than this. That is the
    // panel; the menu itself is wider by the room round it for its shadow (below).
    property real leastWidth: Look.menuMinimumWidth
    property real panelWidth: Math.max(leastWidth, widestItem + menu.look.padding[1] + menu.look.padding[3])
    implicitWidth: panelWidth + roomLeft + roomRight
    // The height of its entries together. It has to be right before the menu opens: its
    // window is made at the size the menu has then, and is not made taller afterwards.
    // So an entry that is left out says so with `present` (or has no height), never with
    // a height that follows `visible`, which is false for everything in a closed menu.
    readonly property real tall: {
        let sum = 0;
        for (let i = 0; i < menu.count; i++) {
            const entry = menu.itemAt(i);
            if (entry) {
                sum += entry.height;
            }
        }
        return sum;
    }
    implicitHeight: tall + topPadding + bottomPadding

    // The clear room round the menu in its window, for its shadow. The window manager
    // moves a menu whose window would reach off the screen or over the menu bar, so the
    // bar gives a menu it opens only the room there is (MenuBar.open); the shadow is cut
    // off where the room ends.
    property real roomLeft: Look.glassShadowSide
    property real roomRight: Look.glassShadowSide
    property real roomTop: Look.glassShadowTop
    property real roomBottom: Look.glassShadowBottom

    delegate: DropMenuItem {}

    // Opened, nothing is highlighted until the pointer moves in it or a key is pressed:
    // the design's Menu sees to that (Menu.woken), for every shell menu.

    // The room for the shadow is part of the menu, as padding round its entries, and its
    // window is the menu's size. It was once room outside the menu, given with negative
    // insets for Qt to make the window larger by; but Qt 6.10 forgets them when a closed
    // menu changes size (an entry left out or put back), makes the window only the menu's
    // new size, and then squeezes the menu into what is left of it: the last entries were
    // cut off from the second time such a menu was opened.
    topPadding: menu.look.padding[0] + roomTop
    rightPadding: menu.look.padding[1] + roomRight
    bottomPadding: menu.look.padding[2] + roomBottom
    leftPadding: menu.look.padding[3] + roomLeft
    // A further menu hangs off its entry's row by the kit's overlap, counted between the
    // panels, so past the room on both sides of the gap.
    overlap: menu.look.padding[0] + roomLeft + (menu.above && menu.above.roomRight !== undefined ? menu.above.roomRight : 0)

    // The shell's glass, the size of the menu, in a background that also covers the
    // shadow's room. Its corners, rim, hairline and shadow are a real menu's, measured on
    // the design apart from other glass (Look.menuRadius and after).
    background: Item {
        Glass {
            anchors.fill: parent
            anchors.leftMargin: menu.roomLeft
            anchors.rightMargin: menu.roomRight
            anchors.topMargin: menu.roomTop
            anchors.bottomMargin: menu.roomBottom
            radius: Look.menuRadius
            rimBright: Look.menuRimBright
            rimDim: Look.menuRimDim
            hairline: Look.menuHairline
            shadowColor: Look.menuShadow
            shadowOffset: Look.menuShadowOffset
            maskInput: true
        }
    }

    // Coming, it is only made whole again, in case it was opened while still fading.
    enter: Transition {
        NumberAnimation {
            property: "opacity"
            to: 1
            duration: Look.menuAppearTime
        }
    }
    // Going, it waits for the chosen entry to blink off and on (DropMenuItem does the
    // blinking), then fades with the control token's decelerating curve. The window
    // manager must not fade menus as well: its "fadingpopups" effect is to be off.
    exit: Transition {
        SequentialAnimation {
            PauseAnimation {
                duration: menu.chose && !menu.hasty ? 2 * Look.menuBlinkTime : 0
            }
            NumberAnimation {
                property: "opacity"
                to: 0
                duration: menu.hasty ? 0 : D.Motion.control
                easing.type: D.Motion.outCubic
            }
        }
    }

    // Only a menu whose entry was chosen fades. One closed by a press outside it or by
    // Escape goes at once: Qt holds back the presses that come while a menu is going until
    // it has gone, and the press on the menu bar that closed a menu reached the bar only
    // after the fade, too late to be known for that press (MenuBar.press).
    onAboutToHide: if (!menu.chose) menu.swift = true
    onClosed: {
        menu.swift = false;
        menu.chose = false;
    }
}
