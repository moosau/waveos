pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import QtQuick.Templates as T
import WaveOS.Design

// A switch: the kit's Switch, a capsule with a wide knob that crosses it, at any of the
// five sizes. Its looks (off, on and mixed; idle, held and disabled; in the window in use
// or another) are the kit's variants, from Tokens.switchLooks. The knob can be dragged,
// and is clear glass while it is held. The kit draws no label beside a switch, so `text`
// is only what assistive technology reads.
T.Switch {
    id: control

    property int controlSize: Design.Medium
    property bool dark: Tokens.dark
    property bool windowActive: Tokens.alwaysActive || Window.active
    property bool focusRingVisible: visualFocus
    // The kit's third state: neither on nor off, for a setting that is on for some of
    // what it covers. The knob is at the "on" end and a dash shows where the bar would.
    property bool mixed: false
    // The marks in the room the knob leaves: a bar when on, a circle when off, a dash
    // when mixed. WaveOS shows them when its accessibility setting asks for them; the
    // kit's switches show them unless told not to.
    property bool showsStateMarks: false

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property Metrics metrics: Tokens.metrics(controlSize)
    readonly property var look: {
        const selection = mixed ? "mixed" : checked ? "on" : "off";
        const kitState = !enabled ? "disabled" : down ? "clicked" : "idle";
        return Tokens.switchLooks[[selection, kitState, windowActive ? "active" : "inactive"].join(".")];
    }
    // WaveOS track: bgControl at rest (5.5% Light / 8.5% Dark), stronger when held or when
    // the accent is shown grey in an inactive window.
    readonly property real fillOpacity: down ? (Tokens.dark ? 0.16 : 0.14)
                                        : (checked || mixed) && !windowActive ? (Tokens.dark ? 0.13 : 0.10)
                                        : !enabled ? 0.055
                                        : (Tokens.dark ? 0.085 : 0.055)
    // The knob, measured as above: white, at 87% in Dark, and the same when disabled (the kit
    // makes it half-faded glass), with the slider knob's shadow: a close one a little below
    // it and a wide faint one. Held, it is the kit's clear glass.
    readonly property bool knobGlass: look.knobGlass && enabled
    readonly property color knobFill: knobGlass ? look.knobFill : "#ffffffff"
    readonly property var knobShadow: [{ "x": 0, "y": 0.75, "blur": 2, "spread": 0, "color": "#1a000000" },
                                       { "x": 0, "y": 0.5, "blur": 16, "spread": 0, "color": "#08000000" }]

    implicitWidth: implicitIndicatorWidth + leftPadding + rightPadding
    implicitHeight: implicitIndicatorHeight + topPadding + bottomPadding
    padding: 0

    indicator: Item {
        id: track

        readonly property real inset: control.metrics.switchInsetKnob
        // How far along the knob is, 0 at the start (off) and 1 at the end; it follows the
        // pointer while dragged. Mixed rests at the end, as on.
        readonly property real position: control.mixed ? (control.mirrored ? 0 : 1) : control.visualPosition

        implicitWidth: control.metrics.switchWidthTrack
        implicitHeight: control.metrics.switchHeightTrack
        x: control.leftPadding
        y: control.topPadding + (control.availableHeight - height) / 2

        // The kit clips a switch to its capsule: the knob's shadow falls on the track
        // and stops at its edge. Qt clips to rectangles, so the face is drawn into a
        // layer and cut to the capsule's shape.
        Item {
            id: face

            anchors.fill: parent
            layer.enabled: true
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: capsule
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1
            }

            Bezel {
                anchors.fill: parent
                radius: height / 2
                layers: control.look.bezel
                fillOpacity: control.fillOpacity
                opacity: control.look.bezelOpacity
                colors: control.colors
            }

            // The room at the end the knob is not at, and the mark in it.
            Item {
                id: marks

                readonly property color ink: control.colors[control.look.markColor]

                visible: control.showsStateMarks
                x: track.position > 0.5 ? track.inset : track.inset + knob.width
                y: track.inset
                width: track.width - knob.width - 2 * track.inset
                height: knob.height
                opacity: control.look.markOpacity

                Rectangle {
                    visible: control.look.mark === "on"
                    anchors.centerIn: parent
                    width: Tokens.switchMarkOnWidth
                    height: Tokens.switchMarkOnHeight
                    radius: width / 2
                    color: marks.ink
                }
                Rectangle {
                    visible: control.look.mark === "mixed"
                    anchors.centerIn: parent
                    width: Tokens.switchMarkMixedWidth
                    height: Tokens.switchMarkMixedHeight
                    radius: height / 2
                    color: marks.ink
                }
                Rectangle {
                    visible: control.look.mark === "off"
                    anchors.centerIn: parent
                    width: Tokens.switchMarkOffSize
                    height: width
                    radius: width / 2
                    color: "transparent"
                    border.width: Tokens.switchMarkOffStroke
                    border.color: marks.ink
                }
            }

            Item {
                id: knob

                readonly property color fill: control.knobFill

                x: track.inset + track.position * (track.width - width - 2 * track.inset)
                y: track.inset
                width: control.metrics.switchWidthKnob
                height: track.height - 2 * track.inset
                opacity: control.knobGlass ? control.look.knobOpacity : 1

                Behavior on x {
                    // Not while dragged: then it is under the pointer. WaveOS motion: a
                    // clean, interruptible 180ms OutCubic travel with no spring overshoot.
                    enabled: !control.down
                    NumberAnimation {
                        duration: Motion.control
                        easing.type: Motion.outCubic
                    }
                }

                // The kit's shadow does not show through a knob that can be seen through
                // (Figma leaves it out behind see-through paint; Qt would draw it there), so
                // only a solid knob (or Dark's, nearly so) casts one.
                Repeater {
                    model: knob.fill.a > 0.5 ? control.knobShadow : []

                    RectangularShadow {
                        required property var modelData

                        anchors.fill: parent
                        radius: height / 2
                        offset.x: modelData.x
                        offset.y: modelData.y
                        blur: modelData.blur
                        spread: modelData.spread
                        color: modelData.color
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    radius: height / 2
                    color: knob.fill
                    border.width: control.knobGlass ? 0 : 0.5
                    border.color: control.colors.borderHairline
                }

                // Held or disabled, the kit's knob is glass: no paint of its own, light caught
                // just inside its edge (Tokens.switchKnobGlassShadow, a set of white inner
                // shadows Qt Quick cannot draw). A white line just inside the edge is what
                // comes nearest.
                Rectangle {
                    visible: control.knobGlass
                    anchors.fill: parent
                    radius: height / 2
                    color: "transparent"
                    border.width: 1
                    border.color: control.colors.labelsWhite
                }
            }
        }

        Rectangle {
            id: capsule

            anchors.fill: parent
            radius: height / 2
            visible: false
            layer.enabled: true
        }

        FocusRing {
            anchors.fill: parent
            visible: control.focusRingVisible
            radius: height / 2
            color: control.colors.accent
        }
    }
}
