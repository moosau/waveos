import QtQuick
import WaveOSShell

// The World Clock widget, as the design's: the time in four cities on small clock faces,
// the design's own four to start with (Los Angeles, Tokyo, Sydney and Paris). The small one has
// them two by two under their names' first letters; the medium one in a row, each with its
// name, the day there and how far ahead or behind it is. The time in each comes from the
// system's time zones (WidgetData.offset), summer time and all.
Item {
    id: world

    property date now: new Date()
    property string size: "small"
    property bool dimmed: false
    readonly property bool medium: size === "medium"

    // The four time zones chosen in its options; WaveOS's own four until then.
    property var zones: []
    readonly property var cities: {
        const chosen = zones && zones.length === 4 ? zones : [];
        const defaults = [
            { name: "Los Angeles", zone: "America/Los_Angeles" },
            { name: "Tokyo", zone: "Asia/Tokyo" },
            { name: "Sydney", zone: "Australia/Sydney" },
            { name: "Paris", zone: "Europe/Paris" }
        ];
        return defaults.map((city, i) => {
            const zone = chosen[i] || city.zone;
            const name = WidgetData.cityOf(zone);
            return { name: name, short: name.slice(0, 3).toUpperCase(), zone: zone };
        });
    }

    // A city's time: its clock's hands, the day there next to here, and its difference.
    function timeIn(zone) {
        const offset = WidgetData.offset(zone);
        const here = -world.now.getTimezoneOffset() * 60;
        const there = new Date(world.now.getTime() + offset * 1000);
        const dayThere = Date.UTC(there.getUTCFullYear(), there.getUTCMonth(), there.getUTCDate());
        const dayHere = Date.UTC(world.now.getFullYear(), world.now.getMonth(), world.now.getDate());
        const days = Math.round((dayThere - dayHere) / 86400000);
        const minutes = Math.round((offset - here) / 60);
        const whole = Math.floor(Math.abs(minutes) / 60);
        const rest = Math.abs(minutes) % 60;
        return {
            hours: there.getUTCHours(),
            minutes: there.getUTCMinutes(),
            seconds: there.getUTCSeconds(),
            day: days === 0 ? "Today" : days > 0 ? "Tomorrow" : "Yesterday",
            difference: (minutes < 0 ? "-" : "+") + whole + (rest ? ":" + (rest < 10 ? "0" : "") + rest : "") + "HRS"
        };
    }

    width: WidgetMetrics.widgetWidth(size)
    height: WidgetMetrics.widgetHeight(size)

    Repeater {
        model: world.cities

        Item {
            id: city
            required property var modelData
            required property int index
            readonly property var time: world.timeIn(modelData.zone)
            readonly property real diameter: world.medium ? 64 : 52

            // Small: two by two, each in a quarter of the widget. Medium: four abreast.
            x: world.medium ? 10 + index * 81 : (index % 2) * (world.width / 2)
            y: world.medium ? 16 : 12 + Math.floor(index / 2) * 76
            width: world.medium ? 81 : world.width / 2

            MiniClock {
                x: (city.width - width) / 2
                diameter: city.diameter
                hours: city.time.hours
                minutes: city.time.minutes
                seconds: city.time.seconds
                dimmed: world.dimmed
            }
            Column {
                y: city.diameter + (world.medium ? 7 : 3)
                width: city.width

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: world.medium ? city.modelData.name : city.modelData.short
                    elide: Text.ElideRight
                    color: world.dimmed ? WidgetMetrics.widgetDimInk : "#ffffff"
                    font: WidgetMetrics.widgetLabelFont
                }
                Text {
                    visible: world.medium
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: city.time.day
                    color: world.dimmed ? WidgetMetrics.widgetDimSecondary : Qt.rgba(1, 1, 1, 0.65)
                    font: WidgetMetrics.widgetSmallFont
                }
                Text {
                    visible: world.medium
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: city.time.difference
                    color: world.dimmed ? WidgetMetrics.widgetDimSecondary : Qt.rgba(1, 1, 1, 0.65)
                    font: WidgetMetrics.widgetSmallFont
                }
            }
        }
    }
}
