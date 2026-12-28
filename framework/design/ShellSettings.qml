pragma Singleton
import QtQml

// Settings writes these keys and the shell observes them. Keep the on-disk
// spelling stable across releases. Both processes use the same locale default.
QtObject {
    readonly property string file: "waveosshellrc"
    readonly property string clockGroup: "Clock"
    readonly property string previewGroup: "Notifications"
    readonly property string previewKey: "ShowPreviews"
    readonly property string previewDefault: "unlocked"
    readonly property bool use24Hour: !/ap/i.test(Qt.locale().timeFormat(Locale.ShortFormat))
    readonly property bool showDate: true
    readonly property bool showWeekday: true
    readonly property bool showAMPM: true
    readonly property bool showSeconds: false

    readonly property string menuHideKey: "AutoHideMode"
    function menuMode(mode: string, legacy: bool): string {
        if (["always", "desktop", "fullscreen", "never"].includes(mode))
            return mode;
        return legacy ? "always" : "never";
    }
    function hidesMenu(mode: string, fullscreen: bool): bool {
        return mode === "always" || (fullscreen ? mode === "fullscreen" : mode === "desktop");
    }

    function clockDefault(key: string): bool {
        switch (key) {
        case "Use24Hour": return use24Hour;
        case "ShowDate": return showDate;
        case "ShowWeekday": return showWeekday;
        case "ShowAMPM": return showAMPM;
        case "ShowSeconds": return showSeconds;
        default: throw new Error("Unknown clock setting " + key);
        }
    }
}
