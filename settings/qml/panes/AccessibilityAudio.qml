import QtQuick
import WaveOS.Design
import WaveOSSettings

// Accessibility's Audio page: kaccess's visible bell.
AccessibilityPage {
    id: page
    title: "Audio"

    Group {
        Setting {
            title: "Flash the screen when an alert sound occurs"
            subtitle: "The screen flashes when the system bell rings"
            Switch {
                controlSize: Look.switchSize
                checked: page.access("Bell", "VisibleBell")
                onToggled: page.setAccess("Bell", "VisibleBell", checked)
            }
        }
    }
}
