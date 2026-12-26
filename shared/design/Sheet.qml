pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design

// A sheet: the kit's Sheet, a window-coloured panel with a window's corners and shadow,
// over its window, which is dimmed behind it as the kit's dialogs dim theirs (Dialogs /
// Overlay). It is a modal popup, in the middle of its parent; the room round its content
// and between its parts is the kit's small dialog's.
//
//     Sheet {
//         id: sheet
//         Column { spacing: Tokens.sheetLooks.spacing; ... }
//     }
T.Popup {
    id: control

    property bool dark: Tokens.dark
    // A sheet that has to be answered: Escape does not close it, nor does anything else
    // but close() (a step of the setup assistant, say).
    property bool persistent: false

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property var look: Tokens.sheetLooks

    anchors.centerIn: parent
    implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset,
                            implicitContentWidth + leftPadding + rightPadding)
    implicitHeight: Math.max(implicitBackgroundHeight + topInset + bottomInset,
                             implicitContentHeight + topPadding + bottomPadding)
    topPadding: look.padding[0]
    rightPadding: look.padding[1]
    bottomPadding: look.padding[2]
    leftPadding: look.padding[3]
    modal: true
    dim: true
    focus: true
    closePolicy: persistent ? T.Popup.NoAutoClose : T.Popup.CloseOnEscape

    // WaveOS motion: the sheet fades and settles from 98% in a calm OutCubic curve.
    enter: Transition {
        ParallelAnimation {
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Motion.spatial; easing.type: Motion.outCubic }
            NumberAnimation { property: "scale"; from: 0.97; to: 1; duration: Motion.spatial; easing.type: Motion.outCubic }
        }
    }
    exit: Transition {
        ParallelAnimation {
            NumberAnimation { property: "opacity"; from: 1; to: 0; duration: Motion.control; easing.type: Motion.outCubic }
            NumberAnimation { property: "scale"; from: 1; to: 0.98; duration: Motion.control; easing.type: Motion.outCubic }
        }
    }

    // As round as the window it dims: a square one showed at the corners, over what is behind.
    T.Overlay.modal: SquircleRect {
        radius: Window.visibility === Window.Maximized || Window.visibility === Window.FullScreen ? 0 : Tokens.windowRadius
        color: control.colors[control.look.dim[0]]
        opacity: control.look.dim[1]
    }

    background: Item {
        implicitWidth: 2 * control.look.radius
        implicitHeight: 2 * control.look.radius

        KitShadow {
            anchors.fill: parent
            shadows: control.look.shadow
            radius: control.look.radius
        }
        SquircleRect {
            anchors.fill: parent
            radius: control.look.radius
            color: control.colors.windowBackground
            border.width: 1
            border.color: control.colors.borderHairline
        }
    }
}
