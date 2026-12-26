pragma Singleton
import QtQuick
import WaveOS.Design

// The one source of motion for every WaveOS.Design control and container, and for apps
// that draw their own motion with it. WaveOS motion is short, decelerating and
// interruptible: no overshoot, no bounce, no spring wobble. Components take their
// durations and curves from here rather than writing their own.
//
//     NumberAnimation { duration: Motion.control; easing.type: Motion.outCubic }
//
// `reduced` comes from WaveOS's reducedMotion preference (prefs.json); every duration
// collapses to 0 so state changes cross over instantly.
QtObject {
    readonly property bool reducedMotion: Design.reducedMotion
    readonly property bool reduced: reducedMotion

    // Durations in milliseconds.
    readonly property int instant: reduced ? 0 : 100      // hover, highlight, press feedback
    readonly property int control: reduced ? 0 : 180      // switches, checks, buttons, popups
    readonly property int spatial: reduced ? 0 : 260      // sheets, panels, larger travel
    readonly property int workspace: reduced ? 0 : 320    // window and workspace changes

    // Easing curves. OutCubic is the default decelerating curve; OutQuart settles a
    // little more gently for larger moves.
    readonly property int outCubic: Easing.OutCubic
    readonly property int outQuart: Easing.OutQuart
    readonly property int inCubic: Easing.InCubic

    // Bezier-spline forms of the same curves for Easing.BezierSpline, if a control needs
    // a spline (the form QML expects: [x1, y1, x2, y2, 1, 1]).
    readonly property var outCubicCurve: [0.215, 0.61, 0.355, 1, 1, 1]
    readonly property var outQuartCurve: [0.165, 0.84, 0.44, 1, 1, 1]

    // A helper for imperative animations: fills the duration and easing of a
    // NumberAnimation or ColorAnimation with one of the tokens.
    function apply(animation, token) {
        if (!animation)
            return;
        switch (token) {
        case "spatial":
            animation.duration = spatial;
            animation.easing.type = outCubic;
            break;
        case "workspace":
            animation.duration = workspace;
            animation.easing.type = outCubic;
            break;
        case "control":
            animation.duration = control;
            animation.easing.type = outCubic;
            break;
        case "instant":
        default:
            animation.duration = instant;
            animation.easing.type = outCubic;
            break;
        }
    }
}
