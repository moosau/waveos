import QtQuick
import WaveOS.Design as D
import WaveOSShell

// A toggle of Control Center, at whichever of the design's sizes it is given:
// one unit (round): its sign alone, the whole tile white when the thing is on;
// two units across: a round disc with the sign at the start, white when on, and then its
// name and, under that, how it stands;
// two by two: the sign at the top left and the name and how it stands at the foot.
// Two across, the disc and the rest can do different things, as on WaveOS: the disc turns
// the thing on and off (tapped), the name opens it out (opened) where it has more to show.
ControlTile {
    id: toggle

    // The sign: a kind ControlGlyph draws.
    property string glyph: ""
    // For the battery's sign: how full, 0 to 1.
    property real level: 1
    // Words in the disc in place of a sign (an input source's "US").
    property string badge: ""
    property string title: ""
    property string detail: ""
    // The thing is on.
    property bool active: false
    // The sign's colour when on: Control Center's blue, unless the control has its own
    // (Dark Mode's black, Focus's indigo).
    property color signOn: ControlMetrics.controlSignOn
    // The thing cannot be used here: shown faint, and pressing it does nothing but open it.
    property bool unavailable: false
    // Pressing the name opens the control out (opened) rather than doing what the disc does.
    property bool opens: false

    Accessible.role: Accessible.Button
    Accessible.name: title
    Accessible.description: detail
    Accessible.onPressAction: if (!onGlass) {
        if (opensOnPress) opened();
        else tapped();
    }

    readonly property bool round: width < 2 * ControlMetrics.controlUnit
    readonly property bool large: height > ControlMetrics.controlUnit + ControlMetrics.controlGap
    readonly property real faint: toggle.unavailable ? ControlMetrics.controlUnavailable : 1

    width: 2 * ControlMetrics.controlUnit + ControlMetrics.controlGap
    height: ControlMetrics.controlUnit
    on: (toggle.round || toggle.large) && toggle.active
    radius: toggle.large ? ControlMetrics.controlLargeRadius : height / 2
    // Round and large tiles are all disc.
    opensOnPress: toggle.opens && !toggle.round && !toggle.large

    // Two across: the disc.
    Rectangle {
        id: disc
        visible: !toggle.round && !toggle.large
        x: ControlMetrics.controlDiscInset
        anchors.verticalCenter: parent.verticalCenter
        width: ControlMetrics.controlDisc
        height: ControlMetrics.controlDisc
        radius: width / 2
        opacity: toggle.faint
        color: toggle.active ? ControlMetrics.controlDiscOn : ControlMetrics.controlDiscOff
        scale: discPress.pressed ? 0.92 : 1
        Behavior on color {
            ColorAnimation {
                duration: D.Motion.instant
                easing.type: D.Motion.outCubic
            }
        }
        Behavior on scale {
            NumberAnimation {
                duration: discPress.pressed ? D.Motion.instant : D.Motion.control
                easing.type: D.Motion.outCubic
            }
        }
        D.ActionArea {
            label: toggle.title
            id: discPress
            enabled: !toggle.unavailable
            onClicked: toggle.tapped()
        }
    }

    // The sign, on the disc, or alone on a round or large tile.
    ControlGlyph {
        visible: toggle.badge.length === 0
        x: toggle.round ? (parent.width - width) / 2
            : toggle.large ? ControlMetrics.controlDiscInset + (ControlMetrics.controlDisc - width) / 2
            : disc.x + (disc.width - width) / 2
        y: toggle.round ? (parent.height - height) / 2
            : toggle.large ? ControlMetrics.controlDiscInset + (ControlMetrics.controlDisc - height) / 2
            : disc.y + (disc.height - height) / 2
        kind: toggle.glyph
        level: toggle.level
        size: toggle.round ? ControlMetrics.controlRoundSign : toggle.large ? ControlMetrics.controlLargeSign : ControlMetrics.controlDiscSign
        opacity: toggle.faint
        scale: disc.scale
        ink: toggle.active ? toggle.signOn : ControlMetrics.controlColors.labelsVibrantPrimaryAlpha
    }
    Text {
        visible: toggle.badge.length > 0
        anchors.centerIn: toggle.round ? parent : disc
        text: toggle.badge
        textFormat: Text.PlainText
        color: toggle.active ? toggle.signOn : ControlMetrics.controlColors.labelsVibrantPrimaryAlpha
        font: ControlMetrics.controlName
    }

    // Its name and how it stands, measured on the design: both start 56.5 points in (6 past the disc), the name's
    // capitals 19 to 28.5 down the tile, white at 0.85; the second line's 36.3 to 44.6,
    // white at 0.62. Set in the system's font at the sizes and spacing that give the design's
    // heights and widths (ControlMetrics.controlName, controlDetail). With no second line (Focus,
    // when off) the name's middle is the tile's.
    Text {
        id: name
        visible: !toggle.round
        x: toggle.large ? ControlMetrics.controlDiscInset : ControlMetrics.controlNameX
        y: toggle.large ? parent.height - ControlMetrics.controlLargeNameBottom
            : toggle.detail.length > 0 ? ControlMetrics.controlNameY : (parent.height - height) / 2
        width: parent.width - x - ControlMetrics.controlNameEnd
        elide: Text.ElideRight
        text: toggle.title
        textFormat: Text.PlainText
        color: toggle.large && toggle.active ? ControlMetrics.controlColors.labelsBlack : ControlMetrics.controlNameInk
        opacity: toggle.faint
        font: ControlMetrics.controlName
    }
    Text {
        x: name.x
        y: toggle.large ? parent.height - ControlMetrics.controlLargeDetailBottom : ControlMetrics.controlDetailY
        width: name.width
        elide: Text.ElideRight
        visible: !toggle.round && toggle.detail.length > 0
        text: toggle.detail
        textFormat: Text.PlainText
        color: toggle.large && toggle.active ? Qt.rgba(0, 0, 0, 0.55) : ControlMetrics.controlDetailInk
        font: ControlMetrics.controlDetail
    }
}
