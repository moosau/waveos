import QtQuick
import WaveOS.Design
import WaveOSSettings

// Night Shift: warmer colours at night, as WaveOS has it. KWin does it, from kwinrc's
// [NightColor]: Active, and Mode, Constant (always on) or DarkLight (from dusk to dawn). Since
// Plasma 6.5 the dusk and dawn are knighttimed's, in knighttimerc: from where the computer is
// (Source=Location), or at set times ([Times] SunsetStart and SunriseStart, "hh:mm:ss");
// KWin no longer knows the Automatic, Location and Times modes it once had. While the slider
// moves, KWin shows the warmth it would use.
//
// "Turn On Until Tomorrow" is the shell's Control Center's way too: Mode Constant until the
// morning, with [NightColor] WaveOSUntil saying when and WaveOSFrom what it goes back to;
// the shell puts it back when the morning comes (SystemControls).
Pane {
    id: pane
    title: "Night Shift"

    readonly property string file: "kwinrc"
    readonly property string group: "NightColor"
    readonly property string times: "knighttimerc"
    // Goes up every few seconds while the page is open, so what Control Center changes
    // shows here too.
    property int tick: 0
    // A number that changes whenever the files may have: the bindings below read through it,
    // so they are read again. (A true/false that stays true would not wake them.)
    readonly property int fresh: prefs.revision + tick
    readonly property bool active: fresh >= 0 && prefs.read(file, group, "Active", false) === true
    // KWin's own default is DarkLight; a mode of an older KWin counts as what it became.
    readonly property string mode: {
        const written = fresh >= 0 ? String(prefs.read(file, group, "Mode", "DarkLight")) : "DarkLight";
        return written === "Constant" ? "Constant" : "DarkLight";
    }
    readonly property bool manual: fresh >= 0 && prefs.read(file, group, "WaveOSUntil", "") !== ""
    readonly property string from: fresh >= 0 ? String(prefs.read(file, group, "WaveOSFrom", "schedule")) : "schedule"
    readonly property string source: {
        const legacy = fresh >= 0 ? String(prefs.read(file, group, "Mode", "")) : "";
        if (legacy === "Times")
            return "Times";
        return fresh >= 0 ? String(prefs.read(times, "General", "Source", "Location")) : "Location";
    }
    readonly property string schedule: {
        if (manual)
            return from === "off" ? "off" : (source === "Times" ? "custom" : "sunset");
        if (!active)
            return "off";
        if (mode === "Constant")
            return "always";
        return source === "Times" ? "custom" : "sunset";
    }
    readonly property int temperature: fresh >= 0 ? prefs.read(file, group, "NightTemperature", 4500) : 4500

    Timer {
        interval: 2000
        running: pane.visible
        repeat: true
        onTriggered: pane.tick++
    }

    // Every half hour of the day: hh:mm:ss, as knighttimerc writes a time.
    readonly property var halfHours: {
        const list = [];
        for (let minutes = 0; minutes < 24 * 60; minutes += 30) {
            const h = Math.floor(minutes / 60);
            const m = minutes % 60;
            const label = ((h + 11) % 12 + 1) + ":" + (m < 10 ? "0" : "") + m + (h < 12 ? " AM" : " PM");
            list.push({ name: label, value: (h < 10 ? "0" : "") + h + ":" + (m < 10 ? "0" : "") + m + ":00" });
        }
        return list;
    }
    // A time as knighttimerc has it, on the half hour.
    function halfHour(key, fallback) {
        const written = fresh >= 0 ? String(prefs.read(times, "Times", key, fallback)) : fallback;
        const parts = written.split(":");
        const h = Math.max(0, Math.min(23, parseInt(parts[0]) || 0));
        const m = (parseInt(parts[1]) || 0) >= 30 ? 30 : 0;
        return (h < 10 ? "0" : "") + h + ":" + (m < 10 ? "0" : "") + m + ":00";
    }
    // The next morning, for "until tomorrow": the schedule's sunrise when it has set times,
    // else six.
    function nextMorning() {
        const parts = (source === "Times" ? halfHour("SunriseStart", "06:00:00") : "06:00:00").split(":");
        const morning = new Date();
        morning.setHours(parseInt(parts[0]), parseInt(parts[1]), 0, 0);
        if (morning <= new Date())
            morning.setDate(morning.getDate() + 1);
        return Qt.formatDateTime(morning, "yyyy-MM-ddTHH:mm:ss");
    }

    function write(key, value) {
        prefs.write(file, group, key, value);
    }
    function endManual() {
        prefs.reset(file, group, "WaveOSUntil");
        prefs.reset(file, group, "WaveOSFrom");
    }
    function choose(value) {
        endManual();
        pane.write("Active", value !== "off");
        if (value === "always") {
            pane.write("Mode", "Constant");
        } else if (value !== "off") {
            pane.write("Mode", "DarkLight");
            prefs.write(times, "General", "Source", value === "custom" ? "Times" : "Location");
            if (value === "sunset")
                prefs.write(times, "Location", "Automatic", true);
        }
    }
    function setManual(on) {
        if (on) {
            pane.write("WaveOSFrom", pane.active ? "schedule" : "off");
            pane.write("WaveOSUntil", pane.nextMorning());
            pane.write("Active", true);
            pane.write("Mode", "Constant");
        } else {
            const toOff = pane.from === "off";
            endManual();
            if (toOff)
                pane.write("Active", false);
            else
                pane.write("Mode", "DarkLight");
        }
    }

    Group {
        Setting {
            title: "Schedule"
            Picker {
                choices: [
                    { name: "Off", value: "off" },
                    { name: "Sunset to Sunrise", value: "sunset" },
                    { name: "Custom", value: "custom" },
                    { name: "Always On", value: "always" },
                ]
                value: pane.schedule
                onChosen: value => pane.choose(value)
            }
        }
        Setting {
            visible: pane.schedule === "custom"
            title: "From"
            Picker {
                choices: pane.halfHours
                value: pane.halfHour("SunsetStart", "18:00:00")
                onChosen: value => prefs.write(pane.times, "Times", "SunsetStart", value)
            }
        }
        Setting {
            visible: pane.schedule === "custom"
            title: "To"
            Picker {
                choices: pane.halfHours
                value: pane.halfHour("SunriseStart", "06:00:00")
                onChosen: value => prefs.write(pane.times, "Times", "SunriseStart", value)
            }
        }
        Setting {
            visible: pane.schedule !== "always"
            title: "Turn On Until Tomorrow"
            Switch {
                controlSize: Look.switchSize
                checked: pane.manual
                onToggled: pane.setManual(checked)
            }
        }
        Setting {
            title: "Colour temperature"
            // Warmer is a lower temperature: the slider runs from less warm to more warm.
            Range {
                id: warmth
                low: "Less Warm"
                high: "More Warm"
                from: -6000
                to: -2500
                whole: true
                value: -pane.temperature
                onMoved: value => {
                    prefs.callUnsigned("org.kde.KWin", "/org/kde/KWin/NightLight", "org.kde.KWin.NightLight", "preview", -value);
                    previewEnd.restart();
                    pane.write("NightTemperature", -value);
                }
            }
            Timer {
                id: previewEnd
                interval: 1500
                onTriggered: prefs.call("org.kde.KWin", "/org/kde/KWin/NightLight", "org.kde.KWin.NightLight", "stopPreview")
            }
        }
    }
    Note {
        text: pane.schedule === "sunset"
            ? "Night Shift comes on at sunset and goes off at sunrise, from where this computer is."
            : "Night Shift moves the colours of the display to the warmer end of the spectrum after dark, which may help you sleep better."
    }
}
