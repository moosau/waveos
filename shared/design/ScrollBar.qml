import QtQuick
import QtQuick.Templates as T
import WaveOS.Design

// A scroll bar: the kit's Scrollbar (vertical and horizontal), the overlay kind, a thin
// rounded thumb with no track, inset in a strip at the edge of what scrolls. Built on
// ScrollBar, so it is attached to a Flickable (ScrollBar.vertical: ScrollBar {}) and
// `size`, `position` and `policy` are Qt's. It shows while scrolling and while the pointer
// is over it, as WaveOS's overlay scroll bars do, or always where Settings > Appearance says
// so (Design.scrollBarsAlways); `policy: ScrollBar.AlwaysOn` keeps it.
// The thumb is never shorter than the kit's shortest. Its look is Tokens.scrollBarLook.
T.ScrollBar {
    id: control

    property bool dark: Tokens.dark
    property bool windowActive: Tokens.alwaysActive || Window.active

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property bool shown: policy === T.ScrollBar.AlwaysOn || (policy === T.ScrollBar.AsNeeded && size < 1
                                                                     && (Design.scrollBarsAlways || active || hovered))

    implicitWidth: horizontal ? 64 : Tokens.scrollBarWidth
    implicitHeight: horizontal ? Tokens.scrollBarWidth : 64
    padding: Tokens.scrollBarInset
    minimumSize: orientation === Qt.Horizontal ? Tokens.scrollBarThumbMinimum / Math.max(1, availableWidth)
                                               : Tokens.scrollBarThumbMinimum / Math.max(1, availableHeight)
    visible: policy !== T.ScrollBar.AlwaysOff

    contentItem: Rectangle {
        implicitWidth: Tokens.scrollBarThumbWidth
        implicitHeight: Tokens.scrollBarThumbWidth
        radius: Math.min(width, height) / 2
        color: control.colors[Tokens.scrollBarLook.thumb]
        opacity: control.shown ? (control.hovered || control.pressed ? 0.55 : Tokens.scrollBarLook.thumbOpacity) : 0

        Behavior on opacity { NumberAnimation { duration: Motion.instant; easing.type: Motion.outCubic } }
    }
}
