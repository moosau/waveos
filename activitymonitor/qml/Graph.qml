import QtQuick
import WaveOS.Design
import WaveOSActivityMonitor

// One of the footer's graphs, newest sample at the right, as Activity Monitor draws them.
// `stacked`: the series filled one on another from the bottom (CPU Load: System in red,
// User in blue over it), on a scale of 0 to `maximum`. `mirrored`: the first series above
// a line through the middle, the second below it, each scaled to the larger's peak (Disk
// and Network: what came in above, what went out below). `levels`: bars coloured by a
// second series of levels (Memory Pressure).
Canvas {
    id: graph

    property var series: []
    property var colors: []
    property string mode: "stacked"
    property real maximum: 100
    property var levels: []
    property var levelColors: Look.pressureColors
    // How far apart the samples are drawn.
    property real step: 2

    onSeriesChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    function filled(ctx, points, base, colour) {
        ctx.beginPath();
        ctx.moveTo(points[0].x, base);
        for (let i = 0; i < points.length; ++i) {
            ctx.lineTo(points[i].x, points[i].y);
        }
        ctx.lineTo(points[points.length - 1].x, base);
        ctx.closePath();
        ctx.fillStyle = colour;
        ctx.globalAlpha = 0.45;
        ctx.fill();
        ctx.globalAlpha = 1;
        ctx.beginPath();
        for (let i = 0; i < points.length; ++i) {
            if (i === 0) {
                ctx.moveTo(points[i].x, points[i].y);
            } else {
                ctx.lineTo(points[i].x, points[i].y);
            }
        }
        ctx.strokeStyle = colour;
        ctx.lineWidth = 1;
        ctx.stroke();
    }

    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        const w = width, h = height;
        if (!series || series.length === 0 || !series[0] || series[0].length < 1) {
            return;
        }
        const n = Math.min(series[0].length, Math.floor(w / step) + 1);
        const xAt = i => w - (n - 1 - i) * step;
        const tail = s => (s || []).slice(Math.max(0, (s || []).length - n));

        if (mode === "levels") {
            const values = tail(series[0]);
            const lv = tail(levels);
            for (let i = 0; i < values.length; ++i) {
                const v = Math.max(0, Math.min(1, values[i] / maximum));
                const c = levelColors[Math.max(0, Math.min(2, lv[i] || 0))];
                ctx.fillStyle = c;
                ctx.fillRect(xAt(i) - step, h - v * h, step, v * h);
            }
            return;
        }
        if (mode === "mirrored") {
            const up = tail(series[0]), down = tail(series[1]);
            let peak = 1;
            for (let i = 0; i < up.length; ++i) {
                peak = Math.max(peak, up[i] || 0, down[i] || 0);
            }
            const mid = h / 2;
            const top = up.map((v, i) => ({ x: xAt(i), y: mid - (v / peak) * (mid - 1) }));
            const bottom = down.map((v, i) => ({ x: xAt(i), y: mid + (v / peak) * (mid - 1) }));
            if (top.length > 0) {
                filled(ctx, top, mid, colors[0]);
                filled(ctx, bottom, mid, colors[1]);
            }
            ctx.fillStyle = Tokens.colors.labelsQuaternary;
            ctx.fillRect(0, Math.round(mid), w, 1);
            return;
        }
        // Stacked from the bottom.
        let base = new Array(n).fill(0);
        const layers = [];
        for (let s = 0; s < series.length; ++s) {
            const values = tail(series[s]);
            const offset = n - values.length;
            const sums = base.slice();
            for (let i = 0; i < values.length; ++i) {
                sums[offset + i] += values[i] || 0;
            }
            layers.push(sums);
            base = sums;
        }
        // Each series is the band between its sum and the one under it.
        const yOf = v => h - Math.min(1, v / maximum) * h;
        for (let s = 0; s < layers.length; ++s) {
            const colour = colors[s];
            ctx.beginPath();
            for (let i = 0; i < n; ++i) {
                if (i === 0) {
                    ctx.moveTo(xAt(i), yOf(layers[s][i]));
                } else {
                    ctx.lineTo(xAt(i), yOf(layers[s][i]));
                }
            }
            for (let i = n - 1; i >= 0; --i) {
                ctx.lineTo(xAt(i), s > 0 ? yOf(layers[s - 1][i]) : h);
            }
            ctx.closePath();
            ctx.fillStyle = colour;
            ctx.globalAlpha = 0.45;
            ctx.fill();
            ctx.globalAlpha = 1;
            ctx.beginPath();
            for (let i = 0; i < n; ++i) {
                if (i === 0) {
                    ctx.moveTo(xAt(i), yOf(layers[s][i]));
                } else {
                    ctx.lineTo(xAt(i), yOf(layers[s][i]));
                }
            }
            ctx.strokeStyle = colour;
            ctx.lineWidth = 1;
            ctx.stroke();
        }
    }
}
