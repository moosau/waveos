import QtQuick
import QtQuick.Templates as T
import WaveOS.Design

// One key of the keypad: a round key (a capsule where the key is wider than it is tall, as
// the scientific keypad's are). The kit has no calculator keys; the greys are the
// palette's control fill at strengths of its own, the orange Calculator's own, and the
// type is the kit's. Each key has a light rim round its edge.
//
// A key lights up while held and fades back when let go; flash() does the same for a key
// pressed on the keyboard.
T.AbstractButton {
    id: key

    enum Kind {
        // 0 to 9, the point, and +/− beside them.
        Digit,
        // ⌫, AC or C, %.
        Function,
        // ÷ × − + =.
        Operator,
        // The scientific keypad's.
        Scientific
    }

    property int kind: Key.Digit
    // An operator waiting for its operand, or 2nd or Rad while on: drawn the other way
    // round, as the operator just pressed is shown.
    property bool selected: false
    // A symbol drawn in place of the text: one of Symbol's kinds.
    property string symbol: ""
    // Text with superscripts (x², eˣ) is written as rich text: <sup>2</sup>.
    property bool rich: false
    property bool dark: Tokens.dark

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    // Calculator's orange: 255, 139, 0, measured on the operator keys
    // (deeper than the system's orange, which the kit has). Its pictures are all Dark:
    // Light's is taken to be the same.
    readonly property color orange: "#ff8b00"
    // The greys: the control fill, white in Dark and black in Light, at these strengths.
    // Measured by eye against the keys; the kit gives none.
    readonly property real fillStrength: {
        switch (kind) {
        case Key.Function:
            return dark ? 0.34 : 0.17;
        case Key.Scientific:
            return dark ? 0.1 : 0.05;
        default:
            return dark ? 0.18 : 0.08;
        }
    }
    readonly property color fill: {
        if (kind === Key.Operator) {
            if (!selected) {
                return key.orange;
            }
            // Held: white in Dark; in Light, where white would vanish into the glass, a
            // wash of the orange.
            const o = key.orange;
            return dark ? colors.graysWhite : Qt.rgba(o.r, o.g, o.b, 0.2);
        }
        const c = colors.controlFill;
        return Qt.rgba(c.r, c.g, c.b, selected ? fillStrength + (dark ? 0.32 : 0.2) : fillStrength);
    }
    readonly property color ink: {
        if (kind === Key.Operator) {
            return selected ? key.orange : colors.labelsWhite;
        }
        return colors.labelsVibrantPrimary;
    }
    readonly property font face: {
        switch (kind) {
        case Key.Operator:
            // Thin strokes, 17.5 across.
            return Qt.font({ pixelSize: 30, weight: Font.Normal });
        case Key.Scientific:
            return Tokens.title3Regular;
        default:
            // The digits, C and %: their capitals 15.5 high in the same picture.
            return Qt.font({ pixelSize: 22, weight: Font.Medium });
        }
    }

    // Lights the key up and lets it fade, as a click does.
    function flash() {
        glow.opacity = 1;
        fade.restart();
    }

    implicitWidth: 46
    implicitHeight: 46
    focusPolicy: Qt.NoFocus

    // Lit at once when held, faded back when let go.
    onDownChanged: {
        if (down) {
            fade.stop();
            glow.opacity = 1;
        } else {
            fade.restart();
        }
    }

    background: Rectangle {
        radius: Math.min(width, height) / 2
        color: key.fill

        // The rim: a line of light round the edge, white at 14% (measured on the
        // keys: 20 to 25 lighter at the edge on the greys, the orange paler there). Not
        // measured in Light, where it is a little stronger to show on the lighter glass.
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: "transparent"
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, key.dark ? 0.14 : 0.3)
        }

        // The light a held key takes: white on the orange and in Dark, a shade in Light.
        Rectangle {
            id: glow

            anchors.fill: parent
            radius: parent.radius
            color: key.kind === Key.Operator ? Qt.rgba(1, 1, 1, 0.35)
                 : key.dark ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(0, 0, 0, 0.12)
            opacity: 0
            visible: opacity > 0

            NumberAnimation {
                id: fade

                target: glow
                property: "opacity"
                to: 0
                duration: Motion.spatial
                easing.type: Motion.outQuad
            }
        }
    }

    contentItem: Item {
        // A key that cannot be used (a digit Programmer's base has not): its label faint.
        opacity: key.enabled ? 1 : 0.3

        Text {
            anchors.centerIn: parent
            visible: key.symbol === ""
            text: key.text
            textFormat: key.rich ? Text.RichText : Text.PlainText
            font: key.face
            color: key.ink
        }
        Symbol {
            anchors.centerIn: parent
            visible: key.symbol !== ""
            kind: key.symbol
            size: key.kind === Key.Scientific ? 18 : 27
            color: key.ink
        }
    }
}
