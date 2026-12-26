import QtQuick
import QtQuick.Templates as T
import WaveOS.Design

// A progress bar: the kit's Determinate and Indeterminate progress bars, a capsule track
// filled with the accent, in the kit's two thicknesses (Small for Mini and Small controls,
// Medium for the rest). Built on ProgressBar, so `value`, `from`, `to` and
// `indeterminate` are Qt's. Indeterminate, a stretch of the accent fading out behind it
// sweeps across and back, as the kit's six stills of it do; the sweep's speed is WaveOS's
// (the kit has no motion).
T.ProgressBar {
    id: control

    property int controlSize: Design.Medium
    property bool dark: Tokens.dark
    property bool windowActive: Tokens.alwaysActive || Window.active

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property var look: Tokens.progressLooks.bar
    // Measured at the regular size: the bar is
    // 8 points thick (the kit's Medium is 10), and its track black at 6%, or white at 8% in
    // Dark (the kit has 5% in both).
    readonly property real thickness: controlSize <= Design.Small ? Tokens.progressBarHeightSmall : 8
    readonly property real trackOpacity: dark ? 0.085 : 0.055

    implicitWidth: 100
    implicitHeight: thickness

    background: Bezel {
        implicitWidth: 100
        implicitHeight: control.thickness
        radius: height / 2
        layers: control.look.track
        fillOpacity: control.trackOpacity
        opacity: control.look.trackOpacity
        colors: control.colors
    }

    contentItem: Item {
        implicitWidth: 100
        implicitHeight: control.thickness
        clip: control.indeterminate

        // Determinate: the fill, from the start to the value; at nothing, a round dot, as
        // the kit's 0% has.
        Bezel {
            visible: !control.indeterminate
            x: control.mirrored ? parent.width - width : 0
            width: Math.max(height, control.visualPosition * parent.width)
            height: parent.height
            radius: height / 2
            layers: control.look.fill
            opacity: control.look.fillOpacity
            colors: control.colors
        }

        // Indeterminate: the kit's sweep, the accent seen through a fading stretch of
        // the track's length that leads with its opaque end.
        Item {
            id: sweep

            // 0 to 1 across, then back.
            property real phase: 0
            readonly property bool forward: phase <= 1

            visible: control.indeterminate
            width: parent.width * Tokens.progressBarSweep
            height: parent.height
            x: (forward ? phase : 2 - phase) * (parent.width - width)

            NumberAnimation on phase {
                running: control.indeterminate && control.visible && !Motion.reduced
                from: 0
                to: 2
                duration: Tokens.progressSweepDuration
                loops: Animation.Infinite
            }

            Rectangle {
                anchors.fill: parent
                radius: height / 2
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop {
                        position: 0
                        color: sweep.forward ? "transparent" : control.colors.accent
                    }
                    GradientStop {
                        position: 1
                        color: sweep.forward ? control.colors.accent : "transparent"
                    }
                }
            }
        }
    }
}
