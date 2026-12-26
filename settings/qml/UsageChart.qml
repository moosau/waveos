import QtQuick
import QtQuick.Shapes
import WaveOS.Design
import WaveOSSettings

// A chart of time the screen was on, drawn as Battery's level chart is (BatteryChart.qml):
// a blue bar for each hour over the last 24 hours, or for each day over the last 10 (or
// 7), the same lines across and down and the hours or days under it, its scale at the
// right in minutes or hours, as WaveOS's Screen On Usage and Screen Time draw theirs.
// `values` are minutes, one for each bar, oldest first.
Item {
    id: chart

    property var values: []
    // "hours": each bar an hour, ending at `end`; "days": each bar a day, ending today.
    property string slots: "hours"
    property real end: Date.now() / 1000

    readonly property real plotWidth: width - Look.batteryChartAxisWidth
    readonly property real slotWidth: values.length > 0 ? plotWidth / values.length : 0
    // The top of the scale: 60 minutes an hour; for days the next whole hour above the most.
    readonly property real ceiling: slots === "hours" ? 60 : Math.max(60, Math.ceil(Math.max(...values, 1) / 60) * 60)
    function label(minutes) {
        if (slots === "hours")
            return minutes + "m";
        return Math.round(minutes / 60) + "h";
    }
    readonly property var ticks: {
        const list = [];
        const count = values.length;
        for (let i = 0; i < count; ++i) {
            const when = new Date((end - (count - i) * (slots === "hours" ? 3600 : 86400)) * 1000);
            if (slots === "hours") {
                const hour = when.getHours();
                if (hour % 3 !== 0)
                    continue;
                list.push({ x: i * slotWidth, midnight: hour === 0, label: hour === 0 ? "12 A" : hour === 12 ? "12 P" : String(hour % 12),
                            date: list.length === 0 || hour === 0 ? Qt.formatDate(when, "MMM d") : "" });
            } else {
                list.push({ x: i * slotWidth, midnight: false, label: Qt.formatDate(when, count > 7 ? "d" : "ddd"), date: "" });
            }
        }
        return list;
    }

    implicitHeight: Look.batteryChartHeight + Look.batteryChartChargeGap / 2 + Look.batteryChartLabels

    Repeater {
        model: 3
        Rectangle {
            required property int index
            y: Math.round(index * Look.batteryChartHeight / 2)
            width: chart.plotWidth
            height: 1
            color: Tokens.colors.separatorVibrant
            opacity: index === 1 ? 0.6 : 1
        }
    }
    Repeater {
        model: [{ y: 0, v: chart.ceiling }, { y: 0.5, v: chart.ceiling / 2 }, { y: 1, v: 0 }]
        Text {
            required property var modelData
            x: chart.plotWidth + 6
            y: Math.round(modelData.y * Look.batteryChartHeight - height / 2)
            text: chart.label(modelData.v)
            color: Tokens.colors.labelsSecondary
            font: Tokens.subheadlineRegular
        }
    }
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
                y: Look.batteryChartHeight + Look.batteryChartChargeGap / 2
                text: tick.modelData.label
                color: Tokens.colors.labelsSecondary
                font: Tokens.subheadlineRegular
            }
            Text {
                x: 4
                y: Look.batteryChartHeight + Look.batteryChartChargeGap / 2 + Look.batteryChartLabels / 2
                text: tick.modelData.date
                color: Tokens.colors.labelsSecondary
                font: Tokens.subheadlineRegular
            }
        }
    }
    Repeater {
        model: chart.values
        Rectangle {
            required property real modelData
            required property int index
            readonly property real share: Math.min(1, modelData / chart.ceiling)
            visible: modelData > 0
            x: index * chart.slotWidth + (chart.slotWidth - width) / 2
            width: Math.max(2, Math.round(chart.slotWidth * 0.6))
            height: Math.max(1, Math.round(Look.batteryChartHeight * share))
            y: Look.batteryChartHeight - height
            radius: Math.min(2, width / 2)
            color: Tokens.colors.accentsBlue
        }
    }
}
