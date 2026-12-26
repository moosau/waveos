import QtQuick
import WaveOS.Design
import WaveOSSettings

// Accessibility's Screen Reader page: Orca, started by
// kaccess when this is on.
AccessibilityPage {
    id: page
    title: "Screen Reader"

    Group {
        Setting {
            title: "Screen reader"
            subtitle: "Hear what is on the screen read aloud, with Orca"
            Switch {
                controlSize: Look.switchSize
                checked: page.access("ScreenReader", "Enabled")
                onToggled: page.setAccess("ScreenReader", "Enabled", checked)
            }
        }
    }
}
