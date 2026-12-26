import QtQuick
import WaveOS.Design
import WaveOSSettings

// Accessibility's Keyboard page: kaccess's sticky, slow and bounce keys, in the box WaveOS
// 26 calls Hardware.
AccessibilityPage {
    id: page
    title: "Keyboard"

    Group {
        title: "Hardware"

        Setting {
            title: "Sticky Keys"
            subtitle: "Press ⌃, ⌥, ⇧ or Super one at a time for a shortcut"
            Switch {
                controlSize: Look.switchSize
                checked: page.access("Keyboard", "StickyKeys")
                onToggled: page.setAccess("Keyboard", "StickyKeys", checked)
            }
        }
        Setting {
            title: "Slow Keys"
            subtitle: "A key counts only after it is held a moment"
            Switch {
                controlSize: Look.switchSize
                checked: page.access("Keyboard", "SlowKeys")
                onToggled: page.setAccess("Keyboard", "SlowKeys", checked)
            }
        }
        Setting {
            title: "Ignore repeated key presses"
            subtitle: "Bounce keys: a key pressed twice quickly counts once"
            Switch {
                controlSize: Look.switchSize
                checked: page.access("Keyboard", "BounceKeys")
                onToggled: page.setAccess("Keyboard", "BounceKeys", checked)
            }
        }
    }
}
