import QtQuick
import WaveOS.Design
import WaveOSVoiceMemos

// The whole recording in one strip under the waveform, as Voice Memos has it: its peaks
// small, red up to where it is played, a red handle there that can be dragged (or the strip
// clicked) to go anywhere; its start and its length under the ends. In trimming, a yellow
// frame with a handle at each end chooses the part to keep or delete.
Item {
    id: strip

    property var peaks: []
    property real position: 0
    property real duration: 1
    // The least time the strip is wide, however short the recording (Look.stripLeast while
    // recording): the rest of it is empty.
    property real least: 0
    property bool dark: Tokens.dark
    // Trimming: the part chosen, in milliseconds.
    property bool trimming: false
    property real trimFrom: 0
    property real trimTo: 0

    signal scrubbed(real position)
    signal trimChanged(real from, real to)

    implicitHeight: Look.stripHeight + 22

    readonly property real span: Math.max(1, duration, least)

    Rectangle {
        id: track
        width: parent.width
        height: Look.stripHeight
        radius: 4
        color: strip.dark ? Look.bandDark : Look.bandLight

        Canvas {
            id: canvas
            anchors.fill: parent
            anchors.leftMargin: 2
            anchors.rightMargin: 2
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                const n = strip.peaks.length;
                if (n === 0)
                    return;
                const room = width * Math.min(1, strip.duration / strip.span);
                const bars = Math.max(1, Math.floor(room / Look.stripBarPitch));
                const played = strip.position / Math.max(1, strip.duration);
                ctx.lineWidth = 1;
                for (let b = 0; b < bars; b++) {
                    const from = Math.floor(b * n / bars), to = Math.max(from + 1, Math.floor((b + 1) * n / bars));
                    let peak = 0;
                    for (let i = from; i < Math.min(n, to); i++)
                        peak = Math.max(peak, strip.peaks[i]);
                    const x = Math.floor(b * room / bars) + 0.5;
                    const h = Math.max(1, peak * Look.stripBarHeight);
                    ctx.strokeStyle = b / bars <= played ? String(Look.red) : (strip.dark ? "rgba(255,255,255,0.35)" : "rgba(0,0,0,0.28)");
                    ctx.beginPath();
                    ctx.moveTo(x, height / 2 - h / 2);
                    ctx.lineTo(x, height / 2 + h / 2);
                    ctx.stroke();
                }
            }
        }
        Connections {
            target: strip
            function onPeaksChanged() { canvas.requestPaint(); }
            function onPositionChanged() { canvas.requestPaint(); }
            function onDarkChanged() { canvas.requestPaint(); }
            function onWidthChanged() { canvas.requestPaint(); }
        }

        // Where it is played to.
        Rectangle {
            visible: !strip.trimming
            x: strip.position / strip.span * (track.width - width)
            y: -3
            width: 5
            height: track.height + 6
            radius: 2.5
            color: Look.red
        }

        MouseArea {
            anchors.fill: parent
            enabled: !strip.trimming
            onPressed: mouse => strip.scrubbed(Math.max(0, Math.min(1, mouse.x / width)) * strip.span)
            onPositionChanged: mouse => { if (pressed) strip.scrubbed(Math.max(0, Math.min(1, mouse.x / width)) * strip.span); }
        }

        // Trimming: the yellow frame round the part chosen, with its two handles.
        Rectangle {
            id: frame
            visible: strip.trimming
            x: strip.trimFrom / strip.span * track.width
            width: Math.max(10, (strip.trimTo - strip.trimFrom) / strip.span * track.width)
            height: track.height
            color: "transparent"
            border.width: 3
            border.color: Look.trimYellow
            radius: 4
        }
        Repeater {
            model: strip.trimming ? 2 : 0
            Rectangle {
                id: handle
                required property int index
                x: (index === 0 ? frame.x : frame.x + frame.width) - width / 2
                y: -2
                width: 12
                height: track.height + 4
                radius: 3
                color: Look.trimYellow
                Rectangle { anchors.centerIn: parent; width: 2; height: parent.height * 0.45; radius: 1; color: Qt.rgba(0, 0, 0, 0.35) }
                DragHandler {
                    target: null
                    yAxis.enabled: false
                    property real start: 0
                    onActiveChanged: if (active) start = handle.index === 0 ? strip.trimFrom : strip.trimTo
                    onTranslationChanged: {
                        const t = Math.max(0, Math.min(strip.span, start + translation.x / track.width * strip.span));
                        if (handle.index === 0)
                            strip.trimChanged(Math.min(t, strip.trimTo - 100), strip.trimTo);
                        else
                            strip.trimChanged(strip.trimFrom, Math.max(t, strip.trimFrom + 100));
                    }
                }
            }
        }
    }
    Text {
        y: track.height + 8
        text: strip.trimming ? Look.clock(strip.trimFrom) : "0:00"
        color: Tokens.colors.labelsTertiary
        font.pixelSize: WindowMetrics.caption
    }
    Text {
        anchors.right: parent.right
        y: track.height + 8
        text: strip.trimming ? Look.clock(strip.trimTo) : Look.clock(strip.duration)
        color: Tokens.colors.labelsTertiary
        font.pixelSize: WindowMetrics.caption
    }
}
