import QtQuick
import QtQuick.Templates as T
import WaveOS.Design

// A group box: the kit's Group Box, a faint rounded panel that sets a group of controls
// apart, with its title over it. Its content keeps the room a form's group keeps round
// its rows. For a settings form, FormSection draws the kit's form group instead.
T.GroupBox {
    id: control

    property bool dark: Tokens.dark

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property var look: Tokens.formLooks
    readonly property var titleLook: Tokens.listLooks.groupTitle

    implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset,
                            implicitContentWidth + leftPadding + rightPadding,
                            implicitLabelWidth + leftPadding + rightPadding)
    implicitHeight: Math.max(implicitBackgroundHeight + topInset + bottomInset,
                             implicitContentHeight + topPadding + bottomPadding)
    spacing: titleLook.padding[2]
    topPadding: (title !== "" ? implicitLabelHeight + spacing : 0) + look.groupPadding[3]
    leftPadding: look.groupPadding[3]
    rightPadding: look.groupPadding[1]
    bottomPadding: look.groupPadding[3]
    topInset: title !== "" ? implicitLabelHeight + spacing : 0

    label: Text {
        x: control.leftPadding
        text: control.title
        color: control.colors[control.titleLook.label[0]]
        opacity: control.titleLook.label[1]
        font.pixelSize: control.titleLook.font.size
        font.weight: control.titleLook.font.weight
        elide: Text.ElideRight
    }

    background: SquircleRect {
        radius: control.look.groupRadius
        color: control.colors.groupFill
        border.width: 1
        border.color: control.colors.borderHairline
    }
}
