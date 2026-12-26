import QtQuick
import WaveOS.Design
import WaveOSSettings

// Accessibility's Motion page: KDE's animation speed, which reducing motion sets to none,
// so windows and menus appear at once.
AccessibilityPage {
    id: page
    title: "Motion"

    readonly property bool reduced: prefs.revision >= 0 && Number(prefs.read("kdeglobals", "KDE", "AnimationDurationFactor", 1)) === 0

    Group {
        Setting {
            title: "Reduce motion"
            subtitle: "Windows and menus appear without animating"
            Switch {
                controlSize: Look.switchSize
                checked: page.reduced
                onToggled: checked ? prefs.write("kdeglobals", "KDE", "AnimationDurationFactor", 0) : prefs.reset("kdeglobals", "KDE", "AnimationDurationFactor")
            }
        }
    }
}
