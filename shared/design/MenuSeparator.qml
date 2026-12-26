import QtQuick
import QtQuick.Templates as T
import WaveOS.Design

// The line between groups of a menu's items: the kit's Separator, a hairline across the
// row in the middle of its own space.
T.MenuSeparator {
    id: control

    property bool dark: Tokens.dark

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property var look: Tokens.menuLooks
    // The line's colour. Measured: one point of black at a tenth in Light, as the
    // kit's, but of white at 0.14 in Dark, where the kit's is 0.08.
    property color lineColor: {
        const c = control.colors[control.look.separator[0]];
        return control.dark ? Qt.rgba(1, 1, 1, 0.13) : Qt.rgba(c.r, c.g, c.b, c.a * control.look.separator[1]);
    }

    implicitWidth: leftPadding + implicitContentWidth + rightPadding
    implicitHeight: look.separatorHeight
    padding: 0

    contentItem: Item {
        implicitHeight: control.look.separatorHeight

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            height: control.look.separatorThickness
            color: control.lineColor
        }
    }
}
