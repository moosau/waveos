import QtQuick
import WaveOS.Design as D
import WaveOSShell

// One entry of a shell menu: the design system's MenuItem (its name, shortcut, chevron for
// a further menu, and its looks), with what the shell's menus add to it: an entry that can
// be left out, the app's number for it, the blink before its menu goes, and where the
// the design has the tick and the highlight.
D.MenuItem {
    id: entry

    // What the app that owns the menu knows this entry as.
    property int entryId: -1
    // Not set, the entry is left out of its menu and takes no room in it.
    property bool present: true
    visible: present
    height: present ? implicitHeight : 0

    // It was chosen: it stays highlighted while its menu goes, and blinks off once first.
    property bool chosen: false
    property bool lit: true

    // Measured (Look.menuTickEdge, menuTickNameEdge): the tick is 10.5
    // from the panel's edge and the names after it 25, where the design's column puts
    // them at 18 and 36. Both are counted here from where the menu's padding ends.
    readonly property real rowEdge: D.Tokens.menuLooks.padding[3]
    // In an app's menu (DropMenu.perRowSymbols) only an entry with a symbol makes room for
    // it, and further in where the menu has ticks (Look.appMenuSymbolCenter and after).
    readonly property bool rowSymbols: entry.menu ? entry.menu.perRowSymbols === true : false
    readonly property bool symbolRoom: rowSymbols ? entry.icon.source.toString() !== "" : hasSymbolColumn
    readonly property real symbolNameEdge: !rowSymbols ? Look.menuSymbolNameEdge
                                         : hasCheckColumn ? Look.appMenuTickedSymbolNameEdge : Look.appMenuSymbolNameEdge
    readonly property real symbolMiddle: !rowSymbols ? Look.menuSymbolCenter
                                       : hasCheckColumn ? Look.appMenuTickedSymbolCenter : Look.appMenuSymbolCenter
    leftPadding: symbolRoom ? symbolNameEdge - rowEdge
                            : hasCheckColumn ? Look.menuTickNameEdge - rowEdge : 0
    symbolCenter: symbolRoom ? symbolMiddle - symbolNameEdge : NaN
    symbolSize: symbolRoom ? (rowSymbols ? Look.appMenuSymbolSize : Look.menuSymbolSize) : NaN
    // The shortcut, the chevron and a badge end 16.5 short of the panel's edge.
    trailingInset: Look.menuNameEnd - rowEdge

    // A word or two in a capsule at the end of the entry (Store's "3 updates").
    property string badge: ""

    // How wide the entry asks to be, worked out from its words rather than from what is
    // shown: nothing in a closed menu is visible, and the menu's width is needed before it
    // opens. The widest name ends this far from the panel's other edge, as in the design.
    FontMetrics {
        id: type
        font: entry.font
    }
    implicitWidth: leftPadding + Math.ceil(type.advanceWidth(entry.text)) + rightPadding
                   + (entry.shortcut.length > 0 ? 3 * geometry.spacing + shortcutWidth
                      : entry.badge.length > 0 ? 3 * geometry.spacing + badgeBox.implicitWidth : 0)

    FontMetrics {
        id: badgeType
        font.pixelSize: Look.menuBadgeSize
        font.weight: Font.Medium
    }
    Rectangle {
        id: badgeBox
        visible: entry.badge.length > 0
        implicitWidth: Math.ceil(badgeType.advanceWidth(entry.badge)) + 2 * Look.menuBadgePadding
        width: implicitWidth
        height: Look.menuBadgeHeight
        radius: height / 2
        x: entry.width - entry.rightPadding - width
        y: (entry.height - height) / 2
        readonly property color ink: entry.tint(entry.look.label)
        color: entry.highlighted ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(ink.r, ink.g, ink.b, 0.1)
        Text {
            anchors.centerIn: parent
            text: entry.badge
            font: badgeType.font
            color: entry.highlighted ? "white" : entry.tint(entry.look.label)
        }
    }

    onTriggered: {
        if (entry.subMenu) {
            return;
        }
        // Every menu up from this one waits for the blink before it fades.
        for (let above = entry.menu; above; above = above.above) {
            above.chose = true;
        }
        entry.chosen = true;
        blink.restart();
    }
    // Chosen, it keeps the highlight until its menu is gone, wherever the pointer goes.
    onHighlightedChanged: {
        if (entry.chosen && entry.lit && !entry.highlighted) {
            entry.highlighted = true;
        }
    }

    // Off for four frames of sixty a second and on again for three before the fade.
    SequentialAnimation {
        id: blink
        ScriptAction { script: { entry.lit = false; entry.highlighted = false; } }
        PauseAnimation { duration: Look.menuBlinkTime }
        ScriptAction { script: { entry.lit = true; entry.highlighted = true; } }
        // Lit until the menu has faded away.
        PauseAnimation { duration: Look.menuBlinkTime + Look.menuFadeTime + 50 }
        ScriptAction { script: { entry.chosen = false; entry.highlighted = false; } }
    }

    indicator: Sign {
        x: Look.menuTickEdge - entry.rowEdge
        y: (entry.height - height) / 2
        visible: entry.hasCheckColumn && entry.checked
        shape: "tick"
        ink: entry.tint(entry.look.checkmark)
    }

    // The highlight in the measured colour (Look.menuHighlight), not the kit's blue.
    background: D.SquircleRect {
        implicitHeight: entry.metrics.menuHeight
        radius: entry.geometry.highlightRadius
        visible: entry.enabled && entry.highlighted
        color: Look.menuHighlight
    }
}
