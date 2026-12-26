import QtQuick
import WaveOS.Design

// A window's sidebar toggle: macOS's toolbar button (SF Symbols' sidebar.left /
// sidebar.right) on a circle of Liquid Glass, or, on a sidebar's own glass, the flat
// button WaveOS's sidebars carry. A click asks the window to toggle; the window keeps the
// state in `shown`.
//
//     SidebarToggle {
//         shown: prefs.sidebarShown
//         onToggleRequested: prefs.sidebarShown = !prefs.sidebarShown
//     }
//
// The symbol is the one macOS 27 draws (measured from Apple's Notes screenshots): a
// rounded landscape window, an inset vertical divider about a third of the way in, and
// three short rows in the sidebar column. It is the same in both states, as macOS has it;
// the button says which state it is in with its tooltip ("Hide Sidebar  ⌃⌥S" when the
// sidebar shows) and, on a sidebar's glass, a quiet checked wash while the sidebar is
// shown. In a mirrored layout, or with side: "right", the symbol is sidebar.right.
GlassButton {
    id: control

    // Whether the sidebar is showing.
    property bool shown: false
    // "left" (the default), "right" for a sidebar at the window's right, or "auto" to
    // follow LayoutMirroring.
    property string side: "left"
    property string showLabel: "Show Sidebar"
    property string hideLabel: "Hide Sidebar"
    // What goes after the label in the tooltip, as WaveOS's menu bar writes shortcuts
    // (⌃ for Command, ⌥ for Option). Empty for none.
    property string shortcutText: "⌃⌥S"

    signal toggleRequested()

    readonly property bool onRight: side === "right" || (side === "auto" && LayoutMirroring.enabled)

    // On the toolbar's glass: a 36-point circle. On a sidebar's own glass: the 30-point
    // flat button, unless the app gives it a width and height.
    style: GlassButton.Glass
    glyph: onRight ? "sidebarRight" : "sidebarLeft"
    glyphSize: style === GlassButton.Flat ? 18 : 20
    checked: shown
    focusPolicy: Qt.NoFocus
    onClicked: control.toggleRequested()

    ToolTip {
        visible: control.hovered && control.enabled
        text: (control.shown ? control.hideLabel : control.showLabel)
              + (control.shortcutText !== "" ? "  " + control.shortcutText : "")
    }
}
