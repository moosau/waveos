import QtQuick
import WaveOS.Design
import WaveOSSettings

// Accessibility's Display page, in WaveOS's sections: the display, the pointer and
// colour filters. Contrast is shared by WaveOS controls. KWin owns screen effects.
AccessibilityPage {
    id: page
    title: "Display"

    Group {
        title: "Display"

        Setting {
            title: qsTr("Increase contrast")
            subtitle: qsTr("Strengthen text and borders and reduce transparency in WaveOS apps")
            Switch {
                controlSize: Look.switchSize
                Accessible.name: qsTr("Increase contrast")
                checked: Design.increaseContrast
                onToggled: prefs.write("kdeglobals", "WaveOS", "IncreaseContrast", checked)
            }
        }
        Setting {
            title: "Invert colours"
            subtitle: "Hold Super and ⌃ and press I to invert the screen once this is on"
            Switch {
                controlSize: Look.switchSize
                checked: page.effect("invert")
                onToggled: page.setEffect("invert", checked)
            }
        }
    }

    Group {
        title: "Pointer"

        // How big the pointer is, as WaveOS keeps it here (it was Mouse's).
        Setting {
            title: "Pointer size"
            Picker {
                choices: [
                    { name: "Normal", value: 24 },
                    { name: "Large", value: 36 },
                    { name: "Larger", value: 48 },
                    { name: "Largest", value: 64 },
                ]
                value: prefs.revision >= 0 ? prefs.read("kcminputrc", "Mouse", "cursorSize", 24) : 24
                onChosen: value => prefs.write("kcminputrc", "Mouse", "cursorSize", value)
            }
        }
        Setting {
            title: "Shake pointer to locate"
            subtitle: "Move the pointer quickly back and forth to make it bigger for a moment"
            Switch {
                controlSize: Look.switchSize
                checked: page.effect("shakecursor")
                onToggled: page.setEffect("shakecursor", checked)
            }
        }
    }

    Group {
        title: "Colour Filters"

        Setting {
            title: "Colour filters"
            subtitle: "Makes colours easier to tell apart"
            Switch {
                controlSize: Look.switchSize
                checked: page.effect("colorblindnesscorrection")
                onToggled: page.setEffect("colorblindnesscorrection", checked)
            }
        }
    }
}
