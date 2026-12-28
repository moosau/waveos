import QtQuick
import WaveOS.Design
import WaveOSVoiceMemos

// The waveform band, as Voice Memos draws it: a pale band, the design's peaks as thin
// bars mirrored about its middle, a hundred points to a second, with the moment shown under
// the red playhead in the middle (a dot at each end of it); what has been played (or
// recorded) in red, what has not in grey; under the band, a ruler with the seconds. Dragging
// it moves through the recording.
Item {
    id: band

    // 0 to 1 each, `perSecond` of them a second.
    property var peaks: []
    property real perSecond: 10
    // Where the playhead is, in milliseconds, and how long the whole is.
    property real position: 0
    property real duration: 0
    property bool live: false
    property bool dark: Tokens.dark

    signal scrubbed(real position)

    readonly property real waveHeight: height - Look.rulerHeight
    readonly property real step: Look.pointsPerSecond / perSecond

    Rectangle {
        width: parent.width
        height: band.waveHeight
        color: band.dark ? Look.bandDark : Look.bandLight
    }

    Canvas {
        id: canvas
        width: parent.width
        height: band.waveHeight
        renderStrategy: Canvas.Cooperative
        // The recording chosen at the app's start has its peaks before this canvas is made,
        // so there is no change for the connections below to paint on: paint them once here.
        Component.onCompleted: requestPaint()
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            const middle = height / 2;
            const centre = width / 2;
            const nowIndex = band.position / 1000 * band.perSecond;
            const first = Math.max(0, Math.floor(nowIndex - centre / band.step) - 1);
            const last = Math.min(band.peaks.length - 1, Math.ceil(nowIndex + centre / band.step) + 1);
            ctx.lineWidth = 1;
            for (let i = first; i <= last; i++) {
                const x = centre + (i - nowIndex) * band.step;
                const h = Math.max(1, band.peaks[i] * (height - 20));
                ctx.strokeStyle = i <= nowIndex ? String(Look.red) : (band.dark ? "rgba(255,255,255,0.35)" : "rgba(0,0,0,0.28)");
                ctx.beginPath();
                ctx.moveTo(Math.round(x) + 0.5, middle - h / 2);
                ctx.lineTo(Math.round(x) + 0.5, middle + h / 2);
                ctx.stroke();
            }
            // Silence ahead while recording: a dotted line.
            if (band.live) {
                ctx.fillStyle = String(Look.red);
                for (let x = centre + 8; x < centre + 30; x += 6)
                    ctx.fillRect(x, middle, 1.5, 1);
            }
        }
    }
    Connections {
        target: band
        function onPeaksChanged() { canvas.requestPaint(); }
        function onPositionChanged() { canvas.requestPaint(); }
        function onDarkChanged() { canvas.requestPaint(); }
        function onWidthChanged() { canvas.requestPaint(); }
    }

    // The ruler: a tick every quarter second, the seconds under the long ones.
    Item {
        y: band.waveHeight
        width: parent.width
        height: Look.rulerHeight
        clip: true
        Repeater {
            model: Math.max(0, Math.ceil(band.width / (Look.pointsPerSecond / 4)) + 6)
            Item {
                id: tick
                required property int index
                readonly property real firstQuarter: Math.floor((band.position / 1000 - band.width / 2 / Look.pointsPerSecond) * 4)
                readonly property real quarter: firstQuarter + index
                readonly property real at: band.width / 2 + (quarter / 4 - band.position / 1000) * Look.pointsPerSecond
                x: at
                visible: quarter >= 0
                Rectangle {
                    width: 1
                    height: tick.quarter % 4 === 0 ? Look.tickLong : Look.tickShort
                    color: band.dark ? Look.tickDark : Look.tickLight
                }
                Text {
                    visible: tick.quarter % 4 === 0
                    x: -1
                    y: 11
                    text: Look.clock(tick.quarter * 250)
                    color: Tokens.colors.labelsTertiary
                    font.pixelSize: WindowMetrics.caption
                }
            }
        }
    }

    // The playhead.
    Rectangle {
        id: playhead
        x: Math.round(band.width / 2)
        y: -Look.playheadOut
        width: 1
        height: band.waveHeight + 2 * Look.playheadOut
        color: Look.red
        Repeater {
            model: 2
            Rectangle {
                required property int index
                x: (1 - width) / 2
                y: index * playhead.height - height / 2
                width: Look.playheadDot
                height: Look.playheadDot
                radius: width / 2
                color: Look.red
            }
        }
    }

    DragHandler {
        enabled: !band.live
        target: null
        xAxis.enabled: true
        yAxis.enabled: false
        property real startPosition: 0
        onActiveChanged: if (active) startPosition = band.position
        onTranslationChanged: band.scrubbed(Math.max(0, Math.min(band.duration, startPosition - translation.x / Look.pointsPerSecond * 1000)))
    }
}
