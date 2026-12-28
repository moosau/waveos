import QtQuick
import WaveOS.Design
import WaveOSSettings

// Accessibility's Pointer Control page: kaccess's mouse keys.
AccessibilityPage {
    id: page
    title: "Pointer Control"

    Group {
        Setting {
            title: "Mouse Keys"
            subtitle: "Move the pointer with the number keys"
            Switch {
                controlSize: Look.switchSize
                checked: page.access("Mouse", "MouseKeys")
                onToggled: page.setAccess("Mouse", "MouseKeys", checked)
            }
        }
    }
}
