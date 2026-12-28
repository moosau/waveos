import QtQuick
import WaveOS.Design

// The window clips the outer corners. Keep the content boundary square.
Item {
    id: sidebar

    property bool dark: Tokens.dark
    property bool windowActive: Tokens.alwaysActive || Window.active
    // The traffic lights in the sidebar's top row (they go here when there is a sidebar).
    property bool showsControls: true
    // A window with its own backdrop (Weather) can tint that surface in place.
    property color backdropTint: "transparent"
    property color backdropBorder: "transparent"
    readonly property bool tinted: backdropTint.a > 0
    default property alias content: column.data

    readonly property var look: Tokens.sidebarLooks.panel
    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors

    // Where the glass is, in the sidebar's parent, and its corners: the hole a
    // WindowBackground leaves for it.
    readonly property rect glassRect: Qt.rect(x + glass.x, y + glass.y, glass.width, glass.height)
    readonly property real glassRadius: WindowMetrics.radiusFor(sidebar.Window.window)
    // Whether the desktop shows through the glass: the window manager blurs behind it and
    // the window is in use. Otherwise the window's background stays whole under it.
    readonly property bool seeThrough: visible && backdrop.active && backdrop.available

    implicitWidth: look.width
    implicitHeight: 2 * look.margin + look.padding[0] + (showsControls ? look.controlsHeight : 0)
                    + column.implicitHeight + look.padding[2]

    GlassBackdrop {
        id: backdrop
        anchors.fill: glass
        active: sidebar.windowActive && !sidebar.tinted && !Design.reducedTransparency
        radius: sidebar.glassRadius
        leftCornersOnly: true
        saturation: sidebar.look.saturation[sidebar.dark ? 1 : 0]
    }

    Rectangle {
        id: glass
        anchors.fill: parent
        anchors.margins: sidebar.look.margin
        topLeftRadius: sidebar.glassRadius
        bottomLeftRadius: sidebar.glassRadius
        color: Design.increaseContrast ? sidebar.colors.windowBackground
             : sidebar.tinted ? sidebar.backdropTint
             : sidebar.seeThrough ? sidebar.colors.sidebarGlass : sidebar.colors.sidebarGlassInactive
        border.color: sidebar.backdropBorder

        Rectangle {
            anchors.right: parent.right
            height: parent.height
            width: 1
            color: sidebar.colors.controlFill
            opacity: Design.increaseContrast ? 0.7 : sidebar.tinted ? 0 : 0.055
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
