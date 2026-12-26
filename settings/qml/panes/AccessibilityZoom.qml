import QtQuick
import WaveOS.Design
import WaveOSSettings

// Accessibility's Zoom page: KWin's zoom effect, which the keys zoom with once it is on.
AccessibilityPage {
    id: page
    title: "Zoom"

    Group {
        Setting {
            title: "Use keyboard shortcuts to zoom"
            subtitle: "Hold Super and press = or − to zoom in and out"
            Switch {
                controlSize: Look.switchSize
                checked: page.effect("zoom")
                onToggled: page.setEffect("zoom", checked)
            }
        }
    }
}
