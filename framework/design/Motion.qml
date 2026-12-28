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
// Either KDE's animation switch or the standalone preference can reduce motion.
// Finite UI transitions collapse to zero and continuous effects stop at the caller.
QtObject {
    readonly property bool reducedMotion: Design.reducedMotion
    readonly property bool reduced: reducedMotion

    // Durations in milliseconds.
    readonly property int instant: reduced ? 0 : 100      // hover, highlight, press feedback
    readonly property int control: reduced ? 0 : 180      // switches, checks, buttons, popups
    readonly property int spatial: reduced ? 0 : 260      // sheets, panels, larger travel
    readonly property int workspace: reduced ? 0 : 320    // window and workspace changes

    // Feedback and presentation timing. Infinite loops must stop when reduced
    // is true instead of repeating with a zero duration.
    readonly property int feedbackStep: reduced ? 0 : 70
    readonly property int crossfade: reduced ? 0 : 900
    readonly property int slideDrift: 4200
    readonly property int launchHop: 330
    readonly property int activityCycle: 1000
    readonly property int caretOn: 500
    readonly property int caretOff: 380
    readonly property int greetingWrite: reduced ? 0 : 2000
    readonly property int greetingFade: reduced ? 0 : 700
    readonly property int stepSlide: reduced ? 0 : 450
    readonly property int outQuad: Easing.OutQuad
    readonly property int inQuad: Easing.InQuad
    readonly property int inOutQuad: Easing.InOutQuad
    readonly property int inOutSine: Easing.InOutSine
    readonly property int spline: Easing.BezierSpline
    readonly property var dockCurve: [0.45, 0.1, 0.55, 1.0, 1.0, 1.0]
    readonly property var greetingCurve: [0.45, 0.05, 0.55, 0.95, 1.0, 1.0]
    readonly property var stepCurve: [0.2, 0.8, 0.2, 1.0, 1.0, 1.0]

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
