pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import QtQuick.Templates as T
import WaveOS.Design

// A slider: the kit's Slider, a thin track filled with the accent up to a round knob, at
// any of the five sizes, horizontal. Built on Slider, so `value`, `from`, `to`,
// `stepSize`, `snapMode` and the keyboard are Qt's. Idle, held and disabled, in the window
// in use or another: the track is the kit's _Track Filled and _Track Unfilled variants,
// the knob its _Knob (white, and clear glass while held), from Tokens.sliderLooks.
//
// `tickMarks` puts the kit's tick marks under the track (it draws eleven, one for each
// tenth) and gives the knob the kit's ticked size. `centerBiased` fills from the middle
// to the knob instead of from the start, with the kit's mark at the middle: the kit's
// Slider - Center-biased (CenterBiasedSlider is this with it set).
T.Slider {
    id: control

    property int controlSize: Design.Medium
    property bool dark: Tokens.dark
    property bool windowActive: Tokens.alwaysActive || Window.active
    property bool focusRingVisible: visualFocus
    // How many tick marks, evenly from end to end; 0 for none.
    property int tickMarks: 0
    property bool centerBiased: false
    // Held: the kit's "Clicked" look. Settable, so the gallery can show it.
    property bool held: pressed

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property Metrics metrics: Tokens.metrics(controlSize)
    readonly property string kitState: !enabled ? "disabled" : held ? "clicked" : "idle"
    readonly property string active: windowActive ? "active" : "inactive"
    readonly property bool ticked: tickMarks > 1
    readonly property var unfilled: Tokens.sliderLooks[(centerBiased ? "centredUnfilled." : "unfilled.") + kitState]
    readonly property var filled: Tokens.sliderLooks[(centerBiased ? "centredFilled." : "filled.") + kitState + "." + active]
    readonly property var knobLook: Tokens.sliderLooks["knob." + (ticked ? "ticked." : "default.") + kitState]
    // The knob's size: the kit's ticked knob is narrower at the small sizes, and grows
    // while held.
    readonly property real knobWidth: !ticked ? metrics.sliderKnobWidth
                                     : held ? metrics.sliderKnobWidthTicksClicked : metrics.sliderKnobWidthTicks
    readonly property real knobHeight: !ticked ? metrics.sliderKnobHeight
                                      : held ? metrics.sliderKnobHeightTicksClicked : metrics.sliderKnobHeightTicks
    // The track: as thick as its frame less the kit's inset at each side, reaching past
    // the ends of the knob's travel by the frame's overhang less the inset.
    // WaveOS's track is the whole frame thick, 6 points, and runs the whole width of the
    // slider, its round ends under the knob's outer edge at either end of its travel:
    // measured at the regular size. The kit's is 4 points
    // thick and stops 2 points past the knob's centre.
    readonly property real trackThickness: Tokens.sliderTrackFrame
    readonly property real trackReach: leftPadding
    readonly property real trackY: topPadding + (availableHeight - trackThickness) / 2
    // The greys, measured as above: the unfilled track is black, or white in Dark, at 9.9%,
    // disabled too; the filled part in a window not in use (where the accent goes grey) comes
    // to 22.7% with the track under it, and 16.6% disabled. The kit has 5%, halved when
    // disabled.
    readonly property real unfilledOpacity: dark ? 0.085 : 0.055
    readonly property real filledOpacity: windowActive || held ? -1 : !enabled ? 0.06 / filled.bezelOpacity : 0.12
    // The knob, measured as above: white, at 85% in Dark, with the same look when disabled
    // (the kit fades it to half), and a shadow: a close one, a little below it, and a wide
    // faint one all round. Held, it is the kit's clear glass.
    readonly property color knobFill: knobLook.knobGlass ? knobLook.knobFill : "#ffffffff"
    readonly property var knobShadow: Tokens.switchKnobShadow
    // The knob's centre, from the start of its travel.
    readonly property real knobCentre: leftPadding + visualPosition * availableWidth

    implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset, 100 + leftPadding + rightPadding)
    // As tall as the knob, as WaveOS's are (12, 14, 16 and 20 points at its four sizes:
    // measured as above); with tick marks, the control's height, for the marks below.
    implicitHeight: ticked ? metrics.globalHeight : knobHeight
    // The knob's centre travels the whole width between the paddings, so they are half
    // the widest the knob gets.
    leftPadding: Math.max(metrics.sliderKnobWidth, metrics.sliderKnobWidthTicksClicked) / 2
    rightPadding: leftPadding
    topPadding: 0
    bottomPadding: 0

    background: Item {
        implicitHeight: control.implicitHeight

        // The whole track.
        Bezel {
            x: control.leftPadding - control.trackReach
            y: control.trackY
            width: control.availableWidth + 2 * control.trackReach
            height: control.trackThickness
            radius: height / 2
            layers: control.unfilled.bezel
            fillOpacity: control.unfilledOpacity
            opacity: control.unfilled.bezelOpacity
            colors: control.colors
        }

        // The filled part: from the start to under the knob, or from the middle to the
        // knob (square at the middle end, where the mark is).
        Item {
            readonly property real middle: control.leftPadding + control.availableWidth / 2
            readonly property real from: control.centerBiased ? Math.min(middle, control.knobCentre)
                                                              : control.leftPadding - control.trackReach
            readonly property real to: control.centerBiased ? Math.max(middle, control.knobCentre)
                                                            : control.knobCentre + control.trackReach

            x: from
            y: control.trackY
            width: Math.max(0, to - from)
            height: control.trackThickness
            clip: control.centerBiased

            Bezel {
                // Centre-biased, longer by the radius at the middle end, which the clip
                // cuts square.
                readonly property bool leftOfMiddle: control.knobCentre < parent.middle
                x: control.centerBiased && !leftOfMiddle ? -height / 2 : 0
                width: parent.width + (control.centerBiased ? height / 2 : 0)
                height: parent.height
                radius: height / 2
                layers: control.filled.bezel
                fillOpacity: control.filledOpacity
                opacity: control.filled.bezelOpacity
                colors: control.colors
            }
        }

        // The mark at the middle of a centre-biased slider.
        Rectangle {
            visible: control.centerBiased
            x: control.leftPadding + (control.availableWidth - width) / 2
            y: control.trackY
            width: control.filled.midlineWidth ?? 0
            height: control.trackThickness
            color: control.centerBiased ? control.colors[control.filled.midline] : "transparent"
            opacity: control.centerBiased ? control.filled.midlineOpacity : 0
        }

        // The tick marks: dots under the track, the kit's tick spacing below it, centred on
        // the values they mark.
        Repeater {
            model: control.ticked ? control.tickMarks : 0

            Rectangle {
                required property int index

                x: control.leftPadding + index * control.availableWidth / (control.tickMarks - 1) - width / 2
                y: control.trackY + control.trackThickness + control.metrics.sliderTrackTickSpacing
                width: Tokens.sliderTickSize
                height: width
                radius: width / 2
                color: control.colors[control.unfilled.tick]
                opacity: control.unfilled.tickOpacity
            }
        }
    }

    handle: Item {
        id: knob

        readonly property color fill: control.knobFill

        x: control.knobCentre - width / 2
        y: control.topPadding + (control.availableHeight - height) / 2
        implicitWidth: control.knobWidth
        implicitHeight: control.knobHeight
        opacity: control.knobLook.knobGlass ? control.knobLook.knobOpacity : 1

        // The knob tracks a click with the shared motion token, but never lags the pointer
        // while dragged.
        Behavior on x {
            enabled: !control.pressed
            NumberAnimation { duration: Motion.control; easing.type: Motion.outCubic }
        }
        Behavior on width {
            NumberAnimation { duration: Motion.instant; easing.type: Motion.outCubic }
        }
        Behavior on height {
            NumberAnimation { duration: Motion.instant; easing.type: Motion.outCubic }
        }

        // Only a knob that has paint casts its shadow: see Switch.qml.
        Repeater {
            model: knob.fill.a > 0 ? control.knobShadow : []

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
            radius: Math.min(width, height) / 2
            color: knob.fill
            border.width: 0.5
            border.color: control.colors.borderHairline
        }

        // Held, clear glass: drawn by a white line just inside its edge, as the switch's.
        Rectangle {
            visible: control.knobLook.knobGlass
            anchors.fill: parent
            radius: Math.min(width, height) / 2
            color: "transparent"
            border.width: 1
            border.color: control.colors.labelsWhite
        }

        FocusRing {
            anchors.fill: parent
            visible: control.focusRingVisible
            radius: Math.min(width, height) / 2
            color: control.colors.accent
        }
    }
}
