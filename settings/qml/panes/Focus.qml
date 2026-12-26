import QtQuick
import WaveOS.Design
import WaveOSSettings

// Focus, as WaveOS has it: the Focuses, each in a row with its
// large icon tile, and whether it is on. WaveOS has one, Do Not Disturb, which keeps
// notifications quiet; the shell's moon in the menu bar, Control Center's Focus and
// Search's action turn the same one on and off (plasmanotifyrc, which the shell
// follows as it changes). Other Focuses (Sleep, Personal, Work), their schedules and
// sharing them across devices have nothing behind them here and are left out.
Pane {
    id: pane
    title: "Focus"

    readonly property string file: "plasmanotifyrc"
    readonly property bool quiet: prefs.revision >= 0 && prefs.isFuture(file, "DoNotDisturb", "Until")

    Group {
        Setting {
            title: "Do Not Disturb"
            height: Look.rowHeightDetail
            iconSource: "qrc:/symbols/focus.svg"
            iconColorName: "accentsIndigo"
            iconSize: AccessoryIcon.Large
            Switch {
                controlSize: Look.switchSize
                checked: pane.quiet
                // On until it is turned off, as the shell's own switches do it.
                onToggled: checked ? prefs.write(pane.file, "DoNotDisturb", "Until", new Date(2100, 0, 1)) : prefs.reset(pane.file, "DoNotDisturb", "Until")
            }
        }
    }

    Footer {
        help: "While Do Not Disturb is on, notifications still arrive and wait in Notification Center, but no banners show and no sounds play. Turn it on and off here, in Control Center, or from the moon in the menu bar."
    }
}
