pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design

// A help button: a question mark on a disc, that opens help on what it sits beside. The kit
// has an old one, a small white disc with a shadow, on its internal page; WaveOS's is flat,
// 24 across and the grey of a push button (SECOND_SET_ADDITIONS in build.py). Enabled and
// disabled are the kit's variants, from Tokens.helpButtonLooks. The kit has no held look for
// it: held, the disc has the push button's held backing.
T.Button {
    id: control

    property bool dark: Tokens.dark
    property bool windowActive: Tokens.alwaysActive || Window.active
    property bool focusRingVisible: visualFocus

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property var look: Tokens.helpButtonLooks[enabled ? "idle" : "disabled"]

    implicitWidth: Tokens.helpButtonSize
    implicitHeight: Tokens.helpButtonSize
    padding: 0

    contentItem: Item {
        Glyph {
            anchors.centerIn: parent
            name: control.look.glyph
            size: Tokens.helpButtonGlyphSize
            weight: Font.DemiBold
            color: control.colors[control.look.glyphColor]
            opacity: control.look.glyphOpacity
        }
    }

    background: Item {
        implicitWidth: Tokens.helpButtonSize
        implicitHeight: Tokens.helpButtonSize

        Item {
            anchors.fill: parent
            opacity: control.look.fillOpacity

            Rectangle {
                visible: !control.down
                anchors.fill: parent
                radius: width / 2
                color: control.colors[control.look.fill]
            }

            // Held: the push button's held shade (Tokens.pushButtonLooks, neutral).
            Bezel {
                visible: control.down
                anchors.fill: parent
                radius: width / 2
                layers: Tokens.pushButtonLooks["neutral.off.clicked.active"].bezel
                colors: control.colors
            }
        }

        FocusRing {
            anchors.fill: parent
            visible: control.focusRingVisible
            radius: width / 2
            color: control.colors.accent
        }
    }
}
