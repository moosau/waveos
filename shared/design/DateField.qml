import QtQuick
import WaveOS.Design

// A date or a time to type, as the inspector's: shown as the computer writes it
// ("Sep 12, 2025" where the month comes first, as in the United States; "12 Sep 2025" where
// the day does; "2025 Sep 12" where the year does; "6:00 PM", or "18:00" where the day has 24 hours); what is typed is read in any
// of the usual ways when the field is left or Return is pressed, and a day or time that
// cannot be read is put back. Figures alone (9/12/2025) are read in the computer's order.
TextField {
    id: field

    property date value
    property bool time: false

    signal edited(date value)

    // The computer's order, by its short date: "M" first, "d" first or "y" first.
    readonly property string order: (Qt.locale().dateFormat(Locale.ShortFormat).match(/[Mdy]/) || ["d"])[0]
    readonly property string shown: order === "M" ? "MMM d, yyyy" : order === "y" ? "yyyy MMM d" : "d MMM yyyy"
    readonly property bool twelve: /a/i.test(Qt.locale().timeFormat(Locale.ShortFormat))
    readonly property var formats: time
        ? ["h:mm AP", "h:mmAP", "h:mm ap", "h AP", "hAP", "HH:mm", "H:mm", "H"]
        : [shown, "d MMM yyyy", "d MMMM yyyy", "MMM d, yyyy", "MMMM d, yyyy", "MMM d yyyy", "MMMM d yyyy",
           "yyyy MMM d", "yyyy MMMM d"]
          .concat(order === "M" ? ["M/d/yyyy", "d/M/yyyy"] : ["d/M/yyyy", "M/d/yyyy"])
          .concat(["yyyy-M-d", "yyyy/M/d", "d MMM", "d MMMM", "MMM d", "MMMM d"])

    function show() {
        text = time ? value.toLocaleTimeString(Qt.locale(), twelve ? "h:mm AP" : "HH:mm") : value.toLocaleDateString(Qt.locale(), shown);
    }
    // What is typed, by the first way of writing it that fits, in the computer's language or
    // with English's short months ("Sep", where British English itself has "Sept").
    function parsed(typed) {
        for (const locale of [Qt.locale(), Qt.locale("C")]) {
            for (const format of formats) {
                const found = time ? Date.fromLocaleTimeString(locale, typed.toUpperCase(), format)
                                   : Date.fromLocaleDateString(locale, typed, format);
                if (found && !isNaN(found.getTime()))
                    return { date: found, year: format.indexOf("y") >= 0 };
            }
        }
        return null;
    }
    function read() {
        const found = parsed(text.trim());
        if (found) {
            const next = new Date(value.getTime());
            if (time)
                next.setHours(found.date.getHours(), found.date.getMinutes(), 0, 0);
            else
                next.setFullYear(found.year ? found.date.getFullYear() : value.getFullYear(), found.date.getMonth(), found.date.getDate());
            if (next.getTime() !== value.getTime())
                edited(next);
        }
        show();
    }

    controlSize: Design.Small
    onValueChanged: if (!activeFocus) show()
    Component.onCompleted: show()
    onEditingFinished: read()
    onActiveFocusChanged: if (!activeFocus) read()
}
