import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSSettings

// "Update Tonight", from Software Update: the kit's sheet, for choosing the day and the
// time to update at. At that time the update installs in the background and the computer
// restarts when it is done (updater/waveos-update-schedule); it is woken for it if asleep.
// It opens at the coming night's 2:00, the hour WaveOS keeps for it, or at the time chosen
// before.
Sheet {
    id: sheet

    // The days that can be chosen: today and the six after it, at midnight.
    readonly property var days: {
        const list = [];
        const start = new Date();
        start.setHours(0, 0, 0, 0);
        for (let i = 0; i < 7; ++i) {
            const day = new Date(start.getFullYear(), start.getMonth(), start.getDate() + i);
            list.push({
                value: i,
                name: i === 0 ? "Today" : i === 1 ? "Tomorrow" : Qt.formatDate(day, "dddd, d MMMM"),
                date: day
            });
        }
        return list;
    }
    // Hours as the clock of this language writes them: "2 AM" where it counts to twelve,
    // "02" where it counts to twenty-four.
    readonly property bool twelveHours: /a/i.test(Qt.locale().timeFormat(Locale.ShortFormat))
    readonly property var hours: {
        const list = [];
        for (let h = 0; h < 24; ++h) {
            const name = !twelveHours ? (h < 10 ? "0" : "") + h
                : (h % 12 === 0 ? 12 : h % 12) + (h < 12 ? " " + Qt.locale().amText : " " + Qt.locale().pmText);
            list.push({value: h, name: name});
        }
        return list;
    }
    readonly property var minutes: [0, 15, 30, 45].map(m => ({value: m, name: ":" + (m < 10 ? "0" : "") + m}))

    property int day: 0
    property int hour: 2
    property int minute: 0

    // The time chosen, in seconds since 1970, and whether it is still to come.
    readonly property real when: {
        const base = days[day].date;
        return new Date(base.getFullYear(), base.getMonth(), base.getDate(), hour, minute).getTime() / 1000;
    }
    property real now: Date.now() / 1000
    readonly property bool ahead: when > now + 60

    // Opens at the time chosen before, or at the coming 2:00.
    function ask() {
        now = Date.now() / 1000;
        let at = updates.scheduledAt > 0 ? new Date(updates.scheduledAt * 1000) : null;
        if (!at) {
            at = new Date();
            if (at.getHours() >= 2)
                at.setDate(at.getDate() + 1);
            at.setHours(2, 0, 0, 0);
        }
        const today = new Date();
        today.setHours(0, 0, 0, 0);
        const ofDay = new Date(at.getFullYear(), at.getMonth(), at.getDate());
        day = Math.max(0, Math.min(6, Math.round((ofDay - today) / 86400000)));
        hour = at.getHours();
        minute = at.getMinutes() - at.getMinutes() % 15;
        open();
    }

    parent: T.Overlay.overlay
    width: Look.chooserWidth

    // The time still to come is checked against the clock while the sheet is up.
    Timer {
        running: sheet.visible
        interval: 30 * 1000
        repeat: true
        onTriggered: sheet.now = Date.now() / 1000
    }

    contentItem: Column {
        spacing: Tokens.sheetLooks.spacing / 2

        Text {
            width: parent.width
            text: "Update Tonight"
            color: Tokens.colors.labelsPrimary
            font: Tokens.headlineRegular
        }
        Text {
            width: parent.width
            text: "Choose when to update. WaveOS installs " + updates.version + " in the background and restarts your computer when it is done. Leave it plugged in; it is woken for the update if it is asleep."
            color: Tokens.colors.labelsSecondary
            font: Tokens.subheadlineRegular
            wrapMode: Text.Wrap
        }
        Group {
            Setting {
                title: "Day"
                Picker {
                    choices: sheet.days
                    value: sheet.day
                    onChosen: value => sheet.day = value
                }
            }
            Setting {
                title: "Time"
                Picker {
                    choices: sheet.hours
                    value: sheet.hour
                    onChosen: value => sheet.hour = value
                }
                Picker {
                    choices: sheet.minutes
                    value: sheet.minute
                    onChosen: value => sheet.minute = value
                }
            }
        }
        Text {
            visible: !sheet.ahead
            width: parent.width
            text: "Choose a time that is still to come."
            color: Tokens.colors.accentsRed
            font: Tokens.subheadlineRegular
            wrapMode: Text.Wrap
        }
        Row {
            anchors.right: parent.right
            spacing: Tokens.formLooks.trailingSpacing

            PushButton {
                text: "Cancel"
                onClicked: sheet.close()
            }
            PushButton {
                style: PushButton.Preferred
                enabled: sheet.ahead
                text: "Schedule"
                onClicked: {
                    updates.schedule(Math.round(sheet.when));
                    sheet.close();
                }
            }
        }
    }
}
