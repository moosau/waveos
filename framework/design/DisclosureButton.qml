import QtQuick
import QtQuick.Templates as T
import WaveOS.Design

// A disclosure button: the kit's Disclosure Button, a round push button's backing with a
// chevron that shows more of a window (down) or less (up), as tall as a control of its
// size. Checkable: `checked` is the kit's "Disclosed". Idle, held and disabled, open or
// closed, are the kit's variants, from Tokens.disclosureLooks.
T.Button {
    id: control

    property int controlSize: Design.Medium
    property bool dark: Tokens.dark
    property bool windowActive: Tokens.alwaysActive || Window.active
    property bool focusRingVisible: visualFocus

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property Metrics metrics: Tokens.metrics(controlSize)
    readonly property var look: Tokens.disclosureLooks[["button", checked ? "open" : "closed",
                                                        !enabled ? "disabled" : down ? "clicked" : "idle"].join(".")]

    checkable: true
    implicitWidth: metrics.globalHeight
    implicitHeight: metrics.globalHeight
    padding: 0

    contentItem: Item {
        Glyph {
            anchors.centerIn: parent
            name: control.look.glyph
            size: control.metrics.disclosureFontSize
            weight: Font.Bold
            color: control.colors[control.look.glyphColor]
            opacity: control.look.glyphOpacity
        }
    }

    background: Item {
        implicitWidth: control.metrics.globalHeight
        implicitHeight: control.metrics.globalHeight

        Bezel {
            anchors.fill: parent
            radius: width / 2
            layers: control.look.bezel
            opacity: control.look.bezelOpacity
            colors: control.colors
        }

        FocusRing {
            anchors.fill: parent
            visible: control.focusRingVisible
            radius: width / 2
            color: control.colors.accent
        }
    }
}
