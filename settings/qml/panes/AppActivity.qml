import QtQuick
import WaveOS.Design
import WaveOSSettings

// Screen Time's App & Website Activity, as WaveOS has it: a day or a week; the time the
// screen was on then, and a chart of it (by the hour for a day, by the day for a week);
// then each app with its icon and how long it was in front, the most first.
Pane {
    id: pane
    title: "App & Website Activity"

    // Week (0) or the day (1), as WaveOS's switch puts them.
    property int range: 1
    readonly property var usage: machine.usage()
    readonly property real dayEnd: {
        const end = new Date();
        end.setHours(24, 0, 0, 0);
        return end.getTime() / 1000;
    }

    // The hours that count: today's, or the last seven days'.
    function inRange(key) {
        if (range === 1)
            return key.startsWith(Qt.formatDate(new Date(), "yyyy-MM-dd"));
        return key >= Qt.formatDate(new Date(Date.now() - 6 * 86400000), "yyyy-MM-dd");
    }
    readonly property var values: {
        const list = [];
        if (range === 1) {
            for (let hour = 0; hour < 24; ++hour) {
                const key = Qt.formatDate(new Date(), "yyyy-MM-dd") + "T" + (hour < 10 ? "0" : "") + hour;
                list.push(usage[key] ? usage[key].screen : 0);
            }
        } else {
            for (let i = 6; i >= 0; --i) {
                const day = Qt.formatDate(new Date(Date.now() - i * 86400000), "yyyy-MM-dd");
                let minutes = 0;
                for (const key in usage) {
                    if (key.startsWith(day))
                        minutes += usage[key].screen || 0;
                }
                list.push(minutes);
            }
        }
        return list;
    }
    readonly property int total: values.reduce((sum, v) => sum + v, 0)
    readonly property var apps: {
        const sums = {};
        for (const key in usage) {
            if (!inRange(key))
                continue;
            const apps = usage[key].apps || {};
            for (const app in apps)
                sums[app] = (sums[app] || 0) + apps[app];
        }
        return Object.keys(sums).map(app => ({ app: app, minutes: sums[app] })).sort((a, b) => b.minutes - a.minutes);
    }
    function duration(minutes) {
        const h = Math.floor(minutes / 60);
        const m = minutes % 60;
        return h > 0 ? h + "h " + m + "m" : m + "m";
    }

    Group {
        Item {
            width: parent.width
            height: column.height + 2 * Look.rowControlPadding

            Column {
                id: column
                y: Look.rowControlPadding
                width: parent.width
                spacing: Look.batteryChartSpacing

                SegmentedControl {
                    width: parent.width
                    model: ["Week", "Today"]
                    currentIndex: pane.range
                    onActivated: index => pane.range = index
                }
                Column {
                    spacing: 2
                    Text {
                        text: pane.range === 1 ? "Screen Time today" : "Daily Average"
                        color: Tokens.colors.labelsSecondary
                        font: Tokens.subheadlineRegular
                    }
                    Text {
                        text: pane.duration(pane.range === 1 ? pane.total : Math.round(pane.total / 7))
                        color: Tokens.colors.labelsPrimary
                        font: Tokens.title1Regular
                    }
                }
                UsageChart {
                    width: parent.width
                    slots: pane.range === 1 ? "hours" : "days"
                    end: pane.range === 1 ? pane.dayEnd : Date.now() / 1000
                    values: pane.values
                }
            }
        }
    }

    Group {
        title: "Apps"
        Setting {
            visible: pane.apps.length === 0
            title: "No activity yet"
        }
        Repeater {
            model: pane.apps
            Setting {
                required property var modelData
                readonly property var info: applications.info(modelData.app)
                title: info.name || modelData.app
                appIcon: "image://icon/" + (info.icon || "application-x-executable")
                value: pane.duration(modelData.minutes)
            }
        }
    }
}
