import QtQuick
import WaveOS.Design as Kit
import WaveOSWeather

// Sunrise or sunset, whichever comes next, as WaveOS's: its time large, the sun's path over
// the day as a curve with the sun on it now, and the other one's time at the foot.
Tile {
    id: tile

    // Open-Meteo's times for today ("2026-12-02T06:21"), the place's time now, and how
    // times are written.
    property string sunrise
    property string sunset
    property string nextSunrise
    property string now
    property bool halves: true
    property var clockLabel: function (t) { return t; }

    readonly property bool beforeRise: now !== "" && sunrise !== "" && now < sunrise
    readonly property bool afterSet: now !== "" && sunset !== "" && now >= sunset
    readonly property bool risingNext: beforeRise || afterSet
    readonly property string shown: beforeRise ? sunrise : afterSet ? nextSunrise : sunset

    title: risingNext ? "Sunrise" : "Sunset"
    symbol: "symbol-sunrise"

    function minutesOf(t) {
        return t ? parseInt(t.slice(11, 13)) * 60 + parseInt(t.slice(14, 16)) : 0;
    }

    Text {
        x: Look.tilePadding
        y: 0
        text: tile.shown ? tile.clockLabel(tile.shown) : "--"
        color: "white"
        font.pixelSize: 28
        font.weight: Font.Medium
    }

    // The sun's path: a wave from midnight to midnight, the horizon across it, and the
    // sun where it is now; above the horizon between sunrise and sunset.
    Canvas {
        id: path
        x: Look.tilePadding
        y: 44
        width: tile.width - 2 * Look.tilePadding
        height: 44
        property real rise: tile.minutesOf(tile.sunrise) / 1440
        property real set: tile.minutesOf(tile.sunset) / 1440
        property real at: tile.minutesOf(tile.now) / 1440
        onRiseChanged: requestPaint()
        onSetChanged: requestPaint()
        onAtChanged: requestPaint()
        onWidthChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            const w = width, h = height;
            const noon = (rise + set) / 2;
            const horizon = h * 0.55;
            const amplitude = h * 0.42;
            // Height of the sun at a fraction of the day: a cosine peaking at noon, crossing
            // the horizon at sunrise and sunset.
            const half = Math.max(0.05, (set - rise) / 2);
            const yOf = f => horizon - amplitude * Math.cos((f - noon) / half * Math.PI / 2) * (Math.abs(f - noon) < half * 2 ? 1 : 1);
            ctx.lineWidth = 2.5;
            ctx.lineCap = "round";
            ctx.beginPath();
            for (let i = 0; i <= 96; i++) {
                const f = i / 96;
                const y = Math.max(horizon - amplitude, Math.min(h - 2, yOf(f)));
                if (i === 0) ctx.moveTo(f * w, y); else ctx.lineTo(f * w, y);
            }
            ctx.strokeStyle = "rgba(255,255,255,0.35)";
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(0, horizon);
            ctx.lineTo(w, horizon);
            ctx.lineWidth = 1;
            ctx.strokeStyle = "rgba(255,255,255,0.45)";
            ctx.stroke();
            const sy = Math.max(horizon - amplitude, Math.min(h - 2, yOf(at)));
            ctx.beginPath();
            ctx.arc(at * w, sy, 5, 0, Math.PI * 2);
            ctx.fillStyle = sy <= horizon ? "white" : "rgba(255,255,255,0.5)";
            ctx.fill();
        }
    }

    Text {
        x: Look.tilePadding
        width: tile.width - 2 * Look.tilePadding
        y: parent.height - height - Look.tilePadding
        text: (tile.risingNext ? "Sunset: " + tile.clockLabel(tile.sunset) : "Sunrise: " + tile.clockLabel(tile.nextSunrise || tile.sunrise))
        color: "white"
        font.pixelSize: Kit.Tokens.calloutRegular.pixelSize
        font.weight: Font.Medium
        elide: Text.ElideRight
    }
}
