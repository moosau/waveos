import QtQuick
import WaveOS.Design as Kit
import WaveOSWeather

// The moon, as WaveOS's Weather has it: tonight's phase, drawn, its name, how much of it is
// lit and how long until the next full moon. Worked out from the date (the moon's mean
// cycle from a new moon of January 2000), so it needs nothing from the network.
Tile {
    id: tile

    readonly property real cycle: 29.530588853
    readonly property real age: {
        const reference = Date.UTC(2000, 0, 6, 18, 14);
        const days = (Date.now() - reference) / 86400000;
        return ((days % cycle) + cycle) % cycle;
    }
    readonly property real lit: (1 - Math.cos(2 * Math.PI * age / cycle)) / 2
    readonly property string phase: {
        const names = ["New Moon", "Waxing Crescent", "First Quarter", "Waxing Gibbous", "Full Moon",
                       "Waning Gibbous", "Last Quarter", "Waning Crescent", "New Moon"];
        return names[Math.floor((age / cycle) * 8 + 0.5)];
    }
    readonly property int untilFull: Math.round(((cycle / 2 - age) % cycle + cycle) % cycle)

    title: "Moon"
    symbol: "moon"

    Text {
        x: Look.tilePadding
        y: 2
        width: tile.width - 2 * Look.tilePadding
        text: tile.phase
        color: "white"
        font.pixelSize: 16
        font.weight: Font.DemiBold
        wrapMode: Text.Wrap
    }

    Canvas {
        id: moon
        width: 38
        height: width
        x: Look.tilePadding
        y: 26
        property real age: tile.age
        onAgeChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            const r = width / 2;
            ctx.beginPath();
            ctx.arc(r, r, r, 0, Math.PI * 2);
            ctx.fillStyle = "rgba(255,255,255,0.14)";
            ctx.fill();
            // The lit part: the bright limb's half-disc, and the terminator's half-ellipse
            // added (gibbous) or taken away (crescent).
            const f = age / tile.cycle;
            const waxing = f < 0.5;
            const k = Math.cos(2 * Math.PI * f);
            ctx.beginPath();
            const steps = 48;
            for (let i = 0; i <= steps; i++) {
                const t = -Math.PI / 2 + Math.PI * i / steps;
                const x = r + (waxing ? 1 : -1) * r * Math.cos(t);
                const y = r + r * Math.sin(t);
                if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
            }
            for (let i = steps; i >= 0; i--) {
                const t = -Math.PI / 2 + Math.PI * i / steps;
                const x = r + (waxing ? 1 : -1) * k * r * Math.cos(t);
                const y = r + r * Math.sin(t);
                ctx.lineTo(x, y);
            }
            ctx.closePath();
            ctx.fillStyle = "rgba(245,245,240,0.95)";
            ctx.fill();
        }
    }

    Column {
        x: Look.tilePadding
        width: tile.width - 2 * Look.tilePadding
        y: parent.height - height - Look.tilePadding + 4
        Repeater {
            model: [["Illumination", Math.round(tile.lit * 100) + "%"],
                    ["Full Moon", tile.untilFull === 0 ? "Today" : "In " + tile.untilFull + (tile.untilFull === 1 ? " day" : " days")]]
            Item {
                required property var modelData
                required property int index
                width: parent.width
                height: 24
                Rectangle {
                    visible: parent.index > 0
                    width: parent.width
                    height: 1
                    color: Look.hairline
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: parent.modelData[0]
                    color: "white"
                    font.pixelSize: Kit.Tokens.calloutRegular.pixelSize
                    font.weight: Font.DemiBold
                }
                Text {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: parent.modelData[1]
                    color: Look.secondary
                    font.pixelSize: Kit.Tokens.calloutRegular.pixelSize
                    font.weight: Font.DemiBold
                }
            }
        }
    }
}
