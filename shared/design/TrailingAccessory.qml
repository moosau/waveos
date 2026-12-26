import QtQuick
import QtQuick.Templates as T
import WaveOS.Design

// What ends a settings row when it is not a control: the kit's Trailing Accessories that
// are text, a grey value ("Label") and, after it, a chevron to go further (Detail
// Disclosure), an info mark (Label + Info Button) or a more mark (More Button). It is a
// button: pressing it is going to what the chevron or mark leads to. A row ending in a
// control puts the control there instead (FormRow).
T.AbstractButton {
    id: control

    enum Kind {
        Label,
        Disclosure,
        Info,
        More
    }

    property int kind: TrailingAccessory.Label
    property bool dark: Tokens.dark

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property var look: Tokens.formLooks

    function tint(pair) {
        const c = colors[pair[0]];
        return Qt.rgba(c.r, c.g, c.b, c.a * pair[1]);
    }

    implicitWidth: implicitContentWidth
    implicitHeight: look.detailFont.lineHeight
    padding: 0
    spacing: look.trailingSpacing
    focusPolicy: kind === TrailingAccessory.Label ? Qt.NoFocus : Qt.TabFocus

    font.pixelSize: look.detailFont.size
    font.weight: Tokens.textWeight(look.detailFont.size, look.detailFont.weight)
    font.letterSpacing: Tokens.textSpacing(look.detailFont.size)

    contentItem: Row {
        spacing: control.spacing

        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: control.text !== ""
            text: control.text
            font: control.font
            color: control.tint(control.look.detail)
        }
        Glyph {
            anchors.verticalCenter: parent.verticalCenter
            visible: control.kind !== TrailingAccessory.Label
            width: control.kind === TrailingAccessory.Disclosure ? control.look.chevronWidth : control.look.detailFont.lineHeight
            height: control.look.detailFont.lineHeight
            kind: ["", "chevronRight", "info", "more"][control.kind]
            // The chevron in its type (the kit's, in the room it gives it); the info and
            // more marks fill a square the line's height.
            size: control.kind === TrailingAccessory.Disclosure ? control.look.detailChevronFont.size : control.look.detailFont.lineHeight
            weight: control.kind === TrailingAccessory.Disclosure ? control.look.detailChevronFont.weight : control.look.detailFont.weight
            color: control.kind === TrailingAccessory.Disclosure ? control.tint(control.look.detailChevron)
                                                                  : control.tint(control.look.detail)
        }
    }
}
