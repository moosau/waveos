import QtQuick
import QtQuick.Templates as T
import WaveOS.Design

// A tool tip: the kit's Tooltip, a small near-square label on thick material, the blur
// behind it, and a faint shadow. It is Qt's ToolTip: give a control one as a child and
// show it while the control is hovered.
//
//     PushButton {
//         id: button
//         ToolTip { text: "Saves the file"; visible: button.hovered }
//     }
//
// (Qt's attached ToolTip.text, which belongs to a Qt Quick Controls style, does not use
// this one.)
T.ToolTip {
    id: control

    property bool dark: Tokens.dark

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property var look: Tokens.toolTipLooks

    function tint(pair) {
        const c = colors[pair[0]];
        return Qt.rgba(c.r, c.g, c.b, c.a * pair[1]);
    }

    // Under its control, as WaveOS puts one under the pointer.
    x: parent ? (parent.width - implicitWidth) / 2 : 0
    y: parent ? parent.height : 0
    implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset,
                            implicitContentWidth + leftPadding + rightPadding)
    implicitHeight: Math.max(implicitBackgroundHeight + topInset + bottomInset,
                             implicitContentHeight + topPadding + bottomPadding)
    topPadding: look.padding[0]
    rightPadding: look.padding[1]
    bottomPadding: look.padding[2]
    leftPadding: look.padding[3]
    closePolicy: T.Popup.CloseOnEscape | T.Popup.CloseOnPressOutsideParent | T.Popup.CloseOnReleaseOutsideParent

    enter: Transition {
        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Motion.instant; easing.type: Motion.outCubic }
    }
    exit: Transition {
        NumberAnimation { property: "opacity"; from: 1; to: 0; duration: Motion.instant; easing.type: Motion.outCubic }
    }

    font.pixelSize: look.font.size
    font.weight: look.font.weight

    contentItem: Text {
        text: control.text
        font: control.font
        lineHeight: control.look.font.lineHeight
        lineHeightMode: Text.FixedHeight
        wrapMode: Text.Wrap
        color: control.tint(control.look.label)
    }

    background: Item {
        KitShadow {
            anchors.fill: parent
            shadows: control.look.shadow
            radius: control.look.radius
        }
        GlassBackdrop {
            anchors.fill: parent
            radius: control.look.radius
        }
        SquircleRect {
            anchors.fill: parent
            radius: control.look.radius
            color: control.tint(control.look.fill)
            border.width: 1
            border.color: control.colors.borderHairline
        }
    }
}
