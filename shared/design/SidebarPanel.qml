import QtQuick
import WaveOS.Design

// A window's sidebar: the kit's Sidebars / Example, Liquid Wave floating inside the
// window's edge, the traffic lights in a row at its top, and its items below
// (SidebarSectionHeaders and SidebarItems). Lay it at the window's left edge, the
// window's height; it keeps the kit's margin inside itself.
//
// The glass is WaveOS's sidebar glass: the desktop behind the window, blurred and its
// colour strengthened, shows through it, and only through it. For that the window's
// background has to leave a hole exactly where the glass is: draw it with a
// WindowBackground given this sidebar. In a window not in use the glass is flat, as
// WaveOS draws it.
Item {
    id: sidebar

    property bool dark: Tokens.dark
    property bool windowActive: Tokens.alwaysActive || Window.active
    // The traffic lights in the sidebar's top row (they go here when there is a sidebar).
    property bool showsControls: true
    default property alias content: column.data

    readonly property var look: Tokens.sidebarLooks.panel
    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors

    // Where the glass is, in the sidebar's parent, and its corners: the hole a
    // WindowBackground leaves for it.
    readonly property rect glassRect: Qt.rect(x + glass.x, y + glass.y, glass.width, glass.height)
    readonly property real glassRadius: glass.radius
    // Whether the desktop shows through the glass: the window manager blurs behind it and
    // the window is in use. Otherwise the window's background stays whole under it.
    readonly property bool seeThrough: visible && glass.blurred && windowActive

    implicitWidth: look.width
    implicitHeight: 2 * look.margin + look.padding[0] + (showsControls ? look.controlsHeight : 0)
                    + column.implicitHeight + look.padding[2]

    LiquidWave {
        id: glass

        anchors.fill: parent
        anchors.margins: sidebar.look.margin
        size: LiquidWave.Medium
        dark: sidebar.dark
        radius: sidebar.look.radius
        shadows: sidebar.look.shadow
        saturation: sidebar.look.saturation[sidebar.dark ? 1 : 0]
        fill: {
            const tint = sidebar.seeThrough ? sidebar.look.fill : sidebar.look.inactiveFill;
            const c = sidebar.colors[tint[0]];
            return Qt.rgba(c.r, c.g, c.b, c.a * tint[1]);
        }
    }

    Item {
        id: controlsRow

        x: glass.x
        y: glass.y + sidebar.look.padding[0]
        width: glass.width
        height: sidebar.showsControls ? sidebar.look.controlsHeight : 0
        visible: sidebar.showsControls

        WindowMover {
            anchors.fill: parent
        }
        WindowControls {
            x: sidebar.look.controlsInset
            dark: sidebar.dark
            windowActive: sidebar.windowActive
        }
    }

    Column {
        id: column

        x: glass.x
        y: controlsRow.y + controlsRow.height
        width: glass.width
    }
}
