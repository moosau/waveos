import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSSettings

// Menu Bar, as WaveOS has it: whether the bar hides itself and whether it has a background
// of its own, and how many recent documents its Recent Items lists; then the menu bar's
// controls, each with its icon and a checkbox for whether it is in the menu bar, the Clock
// and Battery with their options. The shell reads them from waveosshellrc as they change,
// so the menu bar follows at once. Rows for what WaveOS's menu bar does not have (Screen
// Mirroring, Now Playing, the apps' own items) are left out; Control Center is always
// there.
Pane {
    id: pane
    title: "Menu Bar"

    readonly property string file: ShellSettings.file
    function shown(key, fallback) {
        return prefs.revision >= 0 ? prefs.read(file, "MenuBar", key, fallback) : fallback;
    }
    function clock(key) {
        const fallback = ShellSettings.clockDefault(key);
        return prefs.revision >= 0 ? prefs.read(file, ShellSettings.clockGroup, key, fallback) : fallback;
    }

    // One of the menu bar's controls: its icon tile and name after a checkbox.
    component Control: Setting {
        required property string key
        property bool initiallyShown: true
        checkable: true
        checked: pane.shown(key, initiallyShown) === true
        onToggled: checked => prefs.write(pane.file, "MenuBar", key, checked)
    }

    Group {
        Setting {
            title: "Automatically hide and show the menu bar"
            Picker {
                choices: [{ name: "Always", value: "always" },
                          { name: "On Desktop Only", value: "desktop" },
                          { name: "In Full Screen Only", value: "fullscreen" },
                          { name: "Never", value: "never" }]
                value: ShellSettings.menuMode(pane.shown(ShellSettings.menuHideKey, ""), pane.shown("AutoHide", false))
                onChosen: value => prefs.write(pane.file, "MenuBar", ShellSettings.menuHideKey, value)
            }
        }
        Setting {
            title: "Show menu bar background"
            Switch {
                controlSize: Look.switchSize
                checked: pane.shown("ShowBackground", false) === true
                onToggled: prefs.write(pane.file, "MenuBar", "ShowBackground", checked)
            }
        }
        Setting {
            title: "Recent documents, applications, and servers"
            Picker {
                choices: [0, 5, 10, 15, 20, 30, 50].map(count => ({ name: count === 0 ? "None" : String(count), value: count }))
                value: Number(pane.shown("RecentItems", 10))
                onChosen: value => prefs.write(pane.file, "MenuBar", "RecentItems", value)
            }
        }
    }

    Group {
        title: "Menu Bar Controls"

        Setting {
            title: "Clock"
            iconSource: "qrc:/symbols/clock.svg"
            iconColorName: "graysGray"
            PushButton {
                text: "Clock Options…"
                onClicked: clockOptions.open()
            }
        }
        Control {
            key: "Search"
            title: "Search"
            iconSource: "qrc:/symbols/magnifier.svg"
        }
        Control {
            key: "WiFi"
            title: "Wi-Fi"
            iconSource: "qrc:/symbols/wifi.svg"
        }
        Control {
            key: "Bluetooth"
            title: "Bluetooth"
            initiallyShown: false
            iconSource: "qrc:/symbols/bluetooth.svg"
        }
        Control {
            key: "Sound"
            title: "Sound"
            initiallyShown: false
            iconSource: "qrc:/symbols/volume-high.svg"
        }
        Control {
            key: "Display"
            title: "Display"
            initiallyShown: false
            iconSource: "qrc:/symbols/display.svg"
        }
        Control {
            visible: battery.present
            key: "Battery"
            title: "Battery"
            iconSource: "qrc:/symbols/battery.svg"
            iconColorName: "accentsGreen"
            PushButton {
                text: "Battery Options…"
                onClicked: batteryOptions.open()
            }
        }
        // Focus: shown while it is on, or always; unticked, never.
        Setting {
            id: focusRow
            readonly property string showing: String(pane.shown("Focus", "active"))
            title: "Focus"
            iconSource: "qrc:/symbols/focus.svg"
            iconColorName: "accentsIndigo"
            checkable: true
            checked: showing !== "never"
            onToggled: checked => prefs.write(pane.file, "MenuBar", "Focus", checked ? "active" : "never")
            Picker {
                enabled: focusRow.showing !== "never"
                choices: [{ name: "Show When Active", value: "active" }, { name: "Always Show", value: "always" }]
                value: focusRow.showing === "always" ? "always" : "active"
                onChosen: value => prefs.write(pane.file, "MenuBar", "Focus", value)
            }
        }
    }

    Footer {
        help: "Choose which controls are in the menu bar. Control Center is always there, and holds the rest. The clock's options set how the date and time are written. With the menu bar hidden automatically, move the pointer to the top edge to show it."
    }

    // Clock Options..., as WaveOS's: the date, then the time.
    Sheet {
        id: clockOptions

        parent: T.Overlay.overlay
        width: Look.chooserWidth

        contentItem: Column {
            spacing: Tokens.sheetLooks.spacing / 2

            Group {
                title: "Date"
                Setting {
                    title: "Show date"
                    Switch {
                        controlSize: Look.switchSize
                        checked: pane.clock("ShowDate") === true
                        onToggled: prefs.write(pane.file, ShellSettings.clockGroup, "ShowDate", checked)
                    }
                }
                Setting {
                    title: "Show the day of the week"
                    Switch {
                        controlSize: Look.switchSize
                        checked: pane.clock("ShowWeekday") === true
                        onToggled: prefs.write(pane.file, ShellSettings.clockGroup, "ShowWeekday", checked)
                    }
                }
            }
            Group {
                title: "Time"
                // Unset, the region's way of writing the time decides (Language & Region).
                Setting {
                    title: "Use a 24-hour clock"
                    Switch {
                        controlSize: Look.switchSize
                        checked: pane.clock("Use24Hour") === true
                        onToggled: prefs.write(pane.file, ShellSettings.clockGroup, "Use24Hour", checked)
                    }
                }
                Setting {
                    title: "Show AM/PM"
                    enabled: !(pane.clock("Use24Hour") === true)
                    Switch {
                        controlSize: Look.switchSize
                        checked: pane.clock("ShowAMPM") === true
                        onToggled: prefs.write(pane.file, ShellSettings.clockGroup, "ShowAMPM", checked)
                    }
                }
                Setting {
                    title: "Display the time with seconds"
                    Switch {
                        controlSize: Look.switchSize
                        checked: pane.clock("ShowSeconds") === true
                        onToggled: prefs.write(pane.file, ShellSettings.clockGroup, "ShowSeconds", checked)
                    }
                }
            }
            PushButton {
                anchors.right: parent.right
                style: PushButton.Preferred
                text: "Done"
                onClicked: clockOptions.close()
            }
        }
    }

    // Battery Options...: the battery's level beside its icon.
    Sheet {
        id: batteryOptions

        parent: T.Overlay.overlay
        width: Look.chooserWidth

        contentItem: Column {
            spacing: Tokens.sheetLooks.spacing / 2

            Group {
                Setting {
                    title: "Show Percentage"
                    Switch {
                        controlSize: Look.switchSize
                        checked: battery.showPercent
                        onToggled: battery.showPercent = checked
                    }
                }
            }
            PushButton {
                anchors.right: parent.right
                style: PushButton.Preferred
                text: "Done"
                onClicked: batteryOptions.close()
            }
        }
    }
}
