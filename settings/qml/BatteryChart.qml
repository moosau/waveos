import QtQuick
import QtQuick.Shapes
import WaveOS.Design
import WaveOSSettings

// Battery's chart of the battery's level, as WaveOS draws it:
// a green bar for each quarter of an hour over the last 24 hours (each two hours over the
// last 10 days), red where the level was under 20%, a pale green band over the time it
// charged and a green line under it; lines across at every quarter, dashed lines down every
// three hours (each day) and a solid one at midnight; 0%, 50% and 100% at the right and the
// hours under it, with the days' dates under those. `points` are Battery.history()`s.
Item {
    id: chart

    property var points: []
    property int hours: 24
    // The time it ends at, seconds since 1970: the hour after now, as Battery sets it.
    property real end: Date.now() / 1000

    readonly property bool days: hours > 24
    readonly property int slots: days ? hours / 2 : hours * 4
    readonly property real slotSeconds: hours * 3600 / slots
    readonly property real start: end - hours * 3600
    readonly property real plotWidth: width - Look.batteryChartAxisWidth
    readonly property real slotWidth: plotWidth / slots

    // Each slot's level, the last read at or before its end (UPower notes the level only as
    // it changes; -1 before the first and after now), and whether it charged in it.
    readonly property var bars: {
        const list = [];
        let at = 0;
        let level = -1;
        const now = Date.now() / 1000;
        for (let i = 0; i < slots; ++i) {
            const until = start + (i + 1) * slotSeconds;
            let charging = false;
            while (at < points.length && points[at].time <= until) {
                level = points[at].percent;
                charging = charging || points[at].charging;
                ++at;
            }
            list.push({ level: start + i * slotSeconds > now ? -1 : level, charging: charging });
        }
        return list;
    }
    // The ticks under it: every three hours (each midnight over 10 days), from the first
    // after its start.
    readonly property var ticks: {
        const list = [];
        const step = days ? 24 * 3600 : 3 * 3600;
        const first = new Date(start * 1000);
        first.setMinutes(0, 0, 0);
        if (days)
            first.setHours(0);
        else
            first.setHours(Math.ceil(first.getHours() / 3) * 3);
        for (let t = first.getTime() / 1000; t < end; t += step) {
            if (t < start)
                continue;
            const when = new Date(t * 1000);
            const hour = when.getHours();
            list.push({
                x: (t - start) / (hours * 3600) * plotWidth,
                midnight: hour === 0,
                label: days ? String(when.getDate())
                    : hour === 0 ? "12 A" : hour === 12 ? "12 P" : String(hour % 12),
                date: days ? "" : (list.length === 0 || hour === 0 ? Qt.formatDate(when, "MMM d") : "")
            });
        }
        return list;
    }

    implicitHeight: Look.batteryChartHeight + Look.batteryChartChargeGap + Look.batteryChartLabels

    // The lines across, at 0, 25, 50, 75 and 100%; 0 and 100 solid.
    Repeater {
        model: 5
        Rectangle {
            required property int index
            x: 0
            y: Math.round(index * Look.batteryChartHeight / 4)
            width: chart.plotWidth
            height: 1
            color: Tokens.colors.separatorVibrant
            opacity: index === 0 || index === 4 ? 1 : 0.6
        }
    }
    // The percentages at the right.
    Repeater {
        model: [{ y: 0, text: "100%" }, { y: 0.5, text: "50%" }, { y: 1, text: "0%" }]
        Text {
            required property var modelData
            x: chart.plotWidth + 6
            y: Math.round(modelData.y * Look.batteryChartHeight - height / 2)
            text: modelData.text
            color: Tokens.colors.labelsSecondary
            font: Tokens.subheadlineRegular
        }
    }
    // The lines down, and the hours and dates under them.
    Repeater {
        model: chart.ticks
        Item {
            id: tick
            required property var modelData
            x: Math.round(modelData.x)
            width: 1
            height: chart.height

            Shape {
                visible: !tick.modelData.midnight
                ShapePath {
                    strokeColor: Tokens.colors.separatorVibrant
                    strokeWidth: 1
                    strokeStyle: ShapePath.DashLine
                    dashPattern: [2, 2]
                    startX: 0.5
                    startY: 0
                    PathLine { x: 0.5; y: chart.height }
                }
            }
            Rectangle {
                visible: tick.modelData.midnight
                width: 1
                height: chart.height
                color: Tokens.colors.separatorVibrant
            }
            Text {
                x: 4
                y: Look.batteryChartHeight + Look.batteryChartChargeGap
                text: tick.modelData.label
                color: Tokens.colors.labelsSecondary
                font: Tokens.subheadlineRegular
            }
            Text {
                x: 4
                y: Look.batteryChartHeight + Look.batteryChartChargeGap + Look.batteryChartLabels / 2
                text: tick.modelData.date
                color: Tokens.colors.labelsSecondary
                font: Tokens.subheadlineRegular
            }
        }
    }
    // The bars, and over the time it charged, the pale band and the line under the chart.
    Repeater {
        model: chart.bars
        Item {
            id: slot
            required property var modelData
            required property int index
            x: index * chart.slotWidth
            width: chart.slotWidth
            height: Look.batteryChartHeight

            Rectangle {
                visible: slot.modelData.charging
                anchors.fill: parent
                color: Tokens.colors.accentsGreen
                opacity: 0.18
            }
            Rectangle {
                visible: slot.modelData.charging
                y: parent.height + Look.batteryChartChargeGap / 2 - height / 2
                width: parent.width
                height: 3
                color: Tokens.colors.accentsGreen
            }
            Rectangle {
                visible: slot.modelData.level >= 0
                x: (parent.width - width) / 2
                width: Math.max(1, Math.round(parent.width * 0.62))
                height: Math.max(1, Math.round(parent.height * slot.modelData.level / 100))
                y: parent.height - height
                color: slot.modelData.level < 20 ? Tokens.colors.accentsRed : Tokens.colors.accentsGreen
            }
        }
    }
}
