import QtQuick
import QtQuick.Templates as T
import WaveOS.Design

// A dial: the kit's Dial (Circular Slider), a round push button's backing with a short
// mark that turns to show the value, as tall as a control of its size. Built on Dial, so
// `value`, `from`, `to`, `startAngle`, `endAngle` and the keyboard are Qt's. Idle, held
// and disabled are the kit's variants, from Tokens.dialLooks.
T.Dial {
    id: control

    property int controlSize: Design.Medium
    property bool dark: Tokens.dark
    property bool windowActive: Tokens.alwaysActive || Window.active
    property bool focusRingVisible: visualFocus
    // Held: the kit's "Clicked" look. Settable, so the gallery can show it.
    property bool held: pressed

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property Metrics metrics: Tokens.metrics(controlSize)
    readonly property var look: Tokens.dialLooks[!enabled ? "disabled" : held ? "clicked" : "idle"]

    implicitWidth: metrics.globalHeight
    implicitHeight: metrics.globalHeight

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

    // The mark: the kit's Dial knob, its inset from the edge, turned about the centre.
    handle: Item {
        x: (control.width - width) / 2
        y: (control.height - height) / 2
        width: control.background.width
        height: control.background.height
        rotation: control.angle

        Rectangle {
            x: (parent.width - width) / 2
            y: control.metrics.dialInsetKnob
            width: Tokens.dialKnobWidth
            height: control.metrics.dialHeightKnob
            radius: width / 2
            color: control.colors[control.look.knob]
            opacity: control.look.knobOpacity
        }
    }
}
