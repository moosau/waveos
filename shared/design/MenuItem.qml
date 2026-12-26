pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design

// A row of a menu: the kit's _Menu Item, with its symbol, label, shortcut and, for a
// submenu, the chevron; checked or mixed in a menu with a checkmark column. Its looks (idle,
// highlighted under the pointer or the keys, disabled, and a submenu's item while its
// submenu is open) are the kit's variants, from Tokens.menuLooks; its sizes are the kit's
// Menu sizes (Metrics.menuHeight, menuFontSize, menuWidthSymbol).
//
// The highlight reaches past the row into the menu's margin, as the kit's does, so the
// row is as wide as the menu's content and its highlight is not cut off by the menu.
T.MenuItem {
    id: control

    property int controlSize: Design.Medium
    property bool dark: Tokens.dark
    // The kit's mixed state for a checkable item: a dash where the checkmark would be,
    // for a setting that is on for some of what it covers.
    property bool mixed: false
    // The key shortcut shown at the end, as it is written: "⌘Z", "⇧⌘Z". The modifier keys
    // are drawn (Glyph), the key after them has a cell of its own, so shortcuts line up.
    property string shortcut: ""
    // Where the symbol's middle is, counted from where the label starts (negative: before
    // it), and how big it is; and how far past the row's end the shortcut or chevron stops
    // short. Left unset, the kit's.
    property real symbolCenter: NaN
    property real symbolSize: NaN
    property real trailingInset: 0
    // Whether the row leaves room for a checkmark and for a symbol (icon.source): the
    // menu's, so that every row of it lines up, or the row's own outside a menu.
    property bool hasCheckColumn: control.menu && control.menu.hasCheckColumn !== undefined
                                  ? control.menu.hasCheckColumn : control.checkable
    // Whether the row opens a submenu (it has one: Qt sets subMenu for a Menu in a Menu),
    // and whether that submenu is open. Settable, for a row drawn outside a menu.
    property bool hasSubmenu: subMenu !== null
    property bool submenuOpen: subMenu ? subMenu.opened : false
    property bool hasSymbolColumn: control.menu && control.menu.hasSymbolColumn !== undefined
                                   ? control.menu.hasSymbolColumn : control.icon.source.toString() !== ""

    // The shortcut taken apart: the modifier keys, by the names Glyph draws them by, and
    // the key. And how wide it is drawn, known without laying it out: nothing in a closed
    // menu is visible, and the menu's width is needed before it opens.
    readonly property var shortcutKeys: {
        const names = { "⌘": "command", "⇧": "shift", "⌥": "option", "⌃": "control" };
        const modifiers = [];
        let key = "";
        for (const c of Array.from(control.shortcut)) {
            if (names[c] && key === "") {
                modifiers.push(names[c]);
            } else {
                key += c;
            }
        }
        return { modifiers: modifiers, key: key };
    }
    readonly property real modifierSize: Math.round(metrics.menuFontSize * 0.85)
    readonly property real keyCellWidth: Math.max(geometry.shortcutKeyWidth, Math.ceil(shortcutType.advanceWidth(shortcutKeys.key)))
    readonly property real shortcutWidth: shortcut === "" ? 0
        : shortcutKeys.modifiers.length * (modifierSize + geometry.shortcutSpacing) + keyCellWidth

    FontMetrics {
        id: shortcutType
        font: control.font
    }

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property Metrics metrics: Tokens.metrics(controlSize)
    readonly property var geometry: Tokens.menuLooks
    readonly property var look: Tokens.menuLooks[
        !enabled ? "disabled"
        : highlighted ? "highlighted"
        : submenuOpen ? "open"
        : "idle"]

    // Where a real menu differs from the kit's colours: measured, an entry's name, symbol,
    // tick and chevron are black at 0.85 in Light and white at 0.85 in Dark, where the kit
    // has 0.9 and 0.96. A shortcut and a disabled entry are its quarter, as the kit's.
    property var inks: ({
        "labelsVibrantPrimaryAlpha": dark ? Qt.rgba(1, 1, 1, 0.85) : Qt.rgba(0, 0, 0, 0.85)
    })

    function tint(pair) {
        const c = inks[pair[0]] !== undefined ? inks[pair[0]] : colors[pair[0]];
        return Qt.rgba(c.r, c.g, c.b, c.a * pair[1]);
    }

    implicitWidth: leftPadding + implicitContentWidth + rightPadding
    implicitHeight: metrics.menuHeight
    leftPadding: (hasCheckColumn ? geometry.checkColumn : 0)
                 + (hasSymbolColumn ? metrics.menuWidthSymbol + geometry.spacing : 0)
    rightPadding: (hasSubmenu ? geometry.chevronWidth + geometry.spacing : 0) + trailingInset
    topPadding: 0
    bottomPadding: 0
    // The highlight reaches this far past the row on each side.
    leftInset: -geometry.highlightOutset
    rightInset: -geometry.highlightOutset
    hoverEnabled: true
    // A row is highlighted when it has the keys' focus, and the menu's window hands the
    // focus to its first row whenever the window manager makes it active, which can be
    // after the menu has opened: so a row never takes the focus itself. The arrow keys
    // still move the highlight; the menu gives the focus to the row it moves to.
    focusPolicy: Qt.NoFocus

    font.pixelSize: metrics.menuFontSize
    font.weight: Tokens.textWeight(metrics.menuFontSize, geometry.labelWeight)
    font.letterSpacing: Tokens.textSpacing(metrics.menuFontSize)

    // The checkmark (or the mixed dash), in its column at the start.
    indicator: Glyph {
        x: control.geometry.checkmarkX
        y: (control.height - height) / 2
        width: control.geometry.checkmarkWidth
        height: control.geometry.checkmarkWidth
        visible: control.hasCheckColumn && (control.checked || control.mixed)
        kind: control.mixed ? "dash" : "check"
        size: control.geometry.checkmarkFont.size
        weight: control.geometry.checkmarkFont.weight
        color: control.tint(control.look.checkmark)
    }

    // A submenu's chevron, at the end.
    arrow: Glyph {
        x: control.width - width - control.trailingInset
        y: (control.height - height) / 2
        width: control.geometry.chevronWidth
        height: control.geometry.chevronWidth
        visible: control.hasSubmenu
        kind: "chevronRight"
        // The kit's chevron is set bold at the label's size, but the symbol is drawn that
        // smaller and finer than this stroke rule does: 5 by 9 with a line of 1.5.
        size: Math.round(control.metrics.menuFontSize * 0.85)
        weight: Font.DemiBold
        color: control.tint(control.look.chevron)
    }

    contentItem: Item {
        implicitWidth: label.implicitWidth + (control.shortcut !== "" ? control.geometry.spacing * 3 + control.shortcutWidth : 0)
        implicitHeight: control.metrics.menuHeight

        // The symbol, in its column before the label, tinted as the label is.
        SymbolIcon {
            x: !isNaN(control.symbolCenter) ? control.symbolCenter - width / 2
               : -control.metrics.menuWidthSymbol - control.geometry.spacing
                 + (control.metrics.menuWidthSymbol - width) / 2
            anchors.verticalCenter: parent.verticalCenter
            width: !isNaN(control.symbolSize) ? control.symbolSize : control.metrics.menuFontSizeSymbol
            height: width
            visible: control.hasSymbolColumn && source.toString() !== ""
            source: control.icon.source
            color: control.tint(control.look.symbol)
        }

        Text {
            id: label

            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, parent.width - (keys.visible ? keys.width + control.geometry.spacing : 0))
            text: control.text
            font: control.font
            color: control.tint(control.look.label)
            elide: Text.ElideRight
        }

        // The shortcut, right-aligned: the modifier keys drawn as WaveOS draws them, close
        // together, then the key in a cell of its own so that the keys of every row line up.
        Item {
            id: keys

            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            visible: control.shortcut !== ""
            implicitWidth: control.shortcutWidth
            width: implicitWidth
            height: parent.height

            Repeater {
                model: control.shortcutKeys.modifiers

                Glyph {
                    required property string modelData
                    required property int index

                    x: index * (control.modifierSize + control.geometry.shortcutSpacing)
                    // Its row is gone first when the shortcut changes and the key is taken away.
                    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
                    width: control.modifierSize
                    height: control.modifierSize
                    name: modelData
                    weight: control.font.weight
                    color: control.tint(control.look.shortcut)
                }
            }
            Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: control.keyCellWidth
                horizontalAlignment: Text.AlignHCenter
                text: control.shortcutKeys.key
                font: control.font
                color: control.tint(control.look.shortcut)
            }
        }
    }

    background: SquircleRect {
        implicitHeight: control.metrics.menuHeight
        radius: control.geometry.highlightRadius
        color: control.look.highlight ? control.tint(control.look.highlight) : "transparent"

        Behavior on color { ColorAnimation { duration: Motion.instant; easing.type: Motion.outCubic } }
    }
}
