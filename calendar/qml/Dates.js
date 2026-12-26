.pragma library

// Days and times as Calendar counts and writes them.

function startOfDay(date) {
    return new Date(date.getFullYear(), date.getMonth(), date.getDate());
}

function addDays(date, days) {
    return new Date(date.getFullYear(), date.getMonth(), date.getDate() + days,
                    date.getHours(), date.getMinutes(), date.getSeconds());
}

function addMonths(date, months) {
    const d = new Date(date.getFullYear(), date.getMonth() + months, 1);
    const last = new Date(d.getFullYear(), d.getMonth() + 1, 0).getDate();
    return new Date(d.getFullYear(), d.getMonth(), Math.min(date.getDate(), last));
}

function sameDay(a, b) {
    return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate();
}

// The first day of the week the date is in, the week starting on `weekStart` (0 Sunday).
function startOfWeek(date, weekStart) {
    const d = startOfDay(date);
    return addDays(d, -((d.getDay() - weekStart + 7) % 7));
}

function weekend(date) {
    return date.getDay() === 0 || date.getDay() === 6;
}

function daysBetween(a, b) {
    return Math.round((startOfDay(b) - startOfDay(a)) / 86400000);
}

// Whether the computer tells the time in twelve hours (AM and PM).
function twelve(locale) {
    return /a/i.test(locale.timeFormat(1));
}

// "6 PM", "6:15 PM": short times drop :00.
function time(date, locale) {
    if (!twelve(locale))
        return date.toLocaleTimeString(locale, "HH:mm");
    return date.toLocaleTimeString(locale, date.getMinutes() === 0 ? "h AP" : "h:mm AP");
}

// "6:00 PM": with its minutes always, as an event's inspector writes it.
function fullTime(date, locale) {
    return date.toLocaleTimeString(locale, twelve(locale) ? "h:mm AP" : "HH:mm");
}

// "Sep 12, 2025", or "12 Sep 2025" where the day is written before the month.
function monthFirst(locale) {
    const format = locale.dateFormat(1);
    return format.indexOf("M") < format.indexOf("d");
}
function day(date, locale) {
    return date.toLocaleDateString(locale, monthFirst(locale) ? "MMM d, yyyy" : "d MMM yyyy");
}
function longDay(date, locale) {
    return date.toLocaleDateString(locale, monthFirst(locale) ? "dddd, MMMM d, yyyy" : "dddd, d MMMM yyyy");
}

// "6–9:15 PM", as an event's block shows its times.
function span(start, end, locale) {
    const a = time(start, locale);
    const b = time(end, locale);
    const am = a.slice(-2);
    if (am === b.slice(-2) && (am === "AM" || am === "PM"))
        return a.slice(0, -3) + "–" + b;
    return a + "–" + b;
}

// The alerts Calendar offers, in minutes before the start.
const alerts = [
    { minutes: -1, text: "None" },
    { minutes: 0, text: "At time of event" },
    { minutes: 5, text: "5 minutes before" },
    { minutes: 10, text: "10 minutes before" },
    { minutes: 15, text: "15 minutes before" },
    { minutes: 30, text: "30 minutes before" },
    { minutes: 60, text: "1 hour before" },
    { minutes: 120, text: "2 hours before" },
    { minutes: 1440, text: "1 day before" },
    { minutes: 2880, text: "2 days before" }
];

// For an all-day event: the day before at 9 AM is 15 hours before its start.
const allDayAlerts = [
    { minutes: -1, text: "None" },
    { minutes: -540, text: "On day of event (9 AM)" },
    { minutes: 900, text: "1 day before (9 AM)" },
    { minutes: 2340, text: "2 days before (9 AM)" },
    { minutes: 9540, text: "1 week before (9 AM)" }
];

// The repeats Calendar offers, as RRULEs.
const repeats = [
    { rule: "", text: "None" },
    { rule: "FREQ=DAILY", text: "Every Day" },
    { rule: "FREQ=WEEKLY", text: "Every Week" },
    { rule: "FREQ=WEEKLY;INTERVAL=2", text: "Every 2 Weeks" },
    { rule: "FREQ=MONTHLY", text: "Every Month" },
    { rule: "FREQ=YEARLY", text: "Every Year" }
];

// How a repeat reads, for one Calendar does not offer by name (another app's).
function repeatText(rule) {
    if (!rule)
        return "None";
    const bare = rule.split(";").filter(p => !/^(UNTIL|COUNT|WKST)=/.test(p)).join(";");
    for (const each of repeats) {
        if (each.rule === bare)
            return each.text;
    }
    return "Custom";
}

// A repeat's end, if it has one: an UNTIL as a date.
function repeatEnd(rule) {
    const m = /UNTIL=(\d{4})(\d{2})(\d{2})/.exec(rule || "");
    return m ? new Date(+m[1], +m[2] - 1, +m[3]) : null;
}

function withRepeatEnd(rule, end) {
    if (!rule)
        return "";
    const parts = rule.split(";").filter(p => !/^(UNTIL|COUNT)=/.test(p));
    if (end) {
        const pad = n => (n < 10 ? "0" : "") + n;
        parts.push("UNTIL=" + end.getFullYear() + pad(end.getMonth() + 1) + pad(end.getDate()) + "T235959Z");
    }
    return parts.join(";");
}
