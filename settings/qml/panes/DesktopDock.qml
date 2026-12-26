import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSSettings

// Desktop & Dock, as WaveOS lays it out: the Dock's size and magnification side by side,
// how a window minimizes and what a double-click on its title bar does, the dots under open
// apps and the bounce of a starting one; the default web browser; Windows' tiling; and
// Shortcuts..., Hot Corners... and help under them. The Dock's settings are the Pear
// Dock's (the dock object), the windows' KWin's (kwinrc), which it reads again when told.
// The Dock's position and its hiding are its panel's. What has nothing behind it here is
// left out: minimizing into the app's icon and the suggested apps (the Dock has neither),
// Stage Manager, the desktop's items and widgets settings, and Overview's Spaces
// options.
Pane {
    id: pane
    title: "Desktop & Dock"

    readonly property string kwin: "kwinrc"
    function kwinValue(group, key, fallback) {
        return prefs.revision >= 0 ? prefs.read(kwin, group, key, fallback) : fallback;
    }
    function setKwin(group, key, value) {
        prefs.write(kwin, group, key, value);
        prefs.reconfigureWindowManager();
    }
    readonly property var browser: applications.defaults.find(kind => kind.kind === "browser") || null

    // A slider under its name, half the box wide, as Keyboard's two (Look.keyboardSliderGap).
    component Half: Column {
        property string title
        default property alias control: holder.data
        width: (parent.width - Look.keyboardSliderGap) / 2
        spacing: 8
        Text {
            text: parent.title
            color: Tokens.colors.labelsPrimary
            font: Tokens.bodyRegular
        }
        Item {
            id: holder
            width: parent.width
            height: childrenRect.height
        }
    }

    Group {
        title: "Dock"
        visible: dock.present

        Item {
            width: parent.width
            height: sliders.height + 2 * Look.rowControlPadding

            Row {
                id: sliders
                y: Look.rowControlPadding
                width: parent.width
                spacing: Look.keyboardSliderGap

                Half {
                    title: "Size"
                    Range {
                        width: parent.width
                        low: "Small"
                        high: "Large"
                        from: 32
                        to: 96
                        value: dock.iconSize
                        onMoved: value => dock.iconSize = Math.round(value)
                    }
                }
                // Off at the far left, as WaveOS's.
                Half {
                    title: "Magnification"
                    Range {
                        width: parent.width
                        low: "Off  Small"
                        high: "Large"
                        from: 0
                        to: 100
                        value: dock.magnification
                        onMoved: value => dock.magnification = value < 4 ? 0 : Math.round(value)
                    }
                }
            }
        }
    }

    Group {
        Setting {
            visible: dock.present
            title: "Dock position on screen"
            Picker {
                choices: [{ name: "Left", value: "left" }, { name: "Bottom", value: "bottom" }, { name: "Right", value: "right" }]
                value: dock.position
                onChosen: value => dock.position = value
            }
        }
        Setting {
            title: "Minimized window animation"
            Picker {
                choices: [{ name: "Genie Effect", value: "genie" }, { name: "Scale Effect", value: "scale" }]
                value: pane.kwinValue("Plugins", "magiclampEnabled", true) === true ? "genie" : "scale"
                onChosen: value => {
                    prefs.write(pane.kwin, "Plugins", "magiclampEnabled", value === "genie");
                    pane.setKwin("Plugins", "squashEnabled", value === "scale");
                }
            }
        }
        Setting {
            title: "Window title bar double-click action"
            Picker {
                choices: [
                    { name: "Zoom", value: "Maximize" },
                    { name: "Minimize", value: "Minimize" },
                    { name: "Do Nothing", value: "Nothing" }
                ]
                value: String(pane.kwinValue("Windows", "TitlebarDoubleClickCommand", "Maximize"))
                onChosen: value => pane.setKwin("Windows", "TitlebarDoubleClickCommand", value)
            }
        }
    }

    Group {
        visible: dock.present
        Setting {
            title: "Minimize windows into application icon"
            Switch {
                controlSize: Look.switchSize
                checked: dock.intoIcon
                onToggled: dock.intoIcon = checked
            }
        }
        Setting {
            title: "Automatically hide and show the Dock"
            Switch {
                controlSize: Look.switchSize
                checked: dock.autoHide
                onToggled: dock.autoHide = checked
            }
        }
        Setting {
            title: "Animate opening applications"
            Switch {
                controlSize: Look.switchSize
                checked: dock.animateLaunch
                onToggled: dock.animateLaunch = checked
            }
        }
        Setting {
            title: "Show indicators for open applications"
            Switch {
                controlSize: Look.switchSize
                checked: dock.showIndicators
                onToggled: dock.showIndicators = checked
            }
        }
        Setting {
            title: "Show suggested and recent apps in Dock"
            Switch {
                controlSize: Look.switchSize
                checked: dock.showRecents
                onToggled: dock.showRecents = checked
            }
        }
    }

    Group {
        visible: pane.browser !== null && pane.browser.choices.length > 0
        Setting {
            title: "Default web browser"
            Picker {
                choices: pane.browser ? pane.browser.choices.map(choice => ({ name: choice.name, value: choice.id })) : []
                value: pane.browser ? pane.browser.current : ""
                onChosen: value => applications.setDefault("browser", value)
            }
        }
    }

    Group {
        title: "Windows"
        Setting {
            title: "Drag windows to left or right edge of screen to tile"
            Switch {
                controlSize: Look.switchSize
                checked: pane.kwinValue("Windows", "ElectricBorderTiling", true) === true
                onToggled: pane.setKwin("Windows", "ElectricBorderTiling", checked)
            }
        }
        Setting {
            title: "Drag windows to menu bar to fill screen"
            Switch {
                controlSize: Look.switchSize
                checked: pane.kwinValue("Windows", "ElectricBorderMaximize", true) === true
                onToggled: pane.setKwin("Windows", "ElectricBorderMaximize", checked)
            }
        }
    }

    Footer {
        help: "Set the Dock's size and how much its icons grow under the pointer, how windows minimize and tile, and what happens when the pointer goes into a corner of the screen. Default Apps... chooses the apps that open each kind of file."

        PushButton {
            text: "Default Apps…"
            onClicked: pane.openPane("Default Apps")
        }
        PushButton {
            text: "Shortcuts…"
            onClicked: pane.openPane("Keyboard Shortcuts")
        }
        PushButton {
            text: "Hot Corners…"
            onClicked: hotCorners.open()
        }
    }

    // Hot Corners..., as WaveOS's: what each corner of the screen does when the pointer goes
    // into it. Overview is WaveOS's own effect, which keeps its own corners
    // ([Effect-waveos_overview] BorderActivate, KWin's numbers for the corners); the
    // rest are KWin's corner actions ([ElectricBorders]).
    Sheet {
        id: hotCorners

        parent: T.Overlay.overlay
        width: Look.chooserWidth

        // KWin's names and numbers for the corners.
        readonly property var corners: [
            { name: "Top Left", key: "TopLeft", number: 7 },
            { name: "Top Right", key: "TopRight", number: 1 },
            { name: "Bottom Left", key: "BottomLeft", number: 5 },
            { name: "Bottom Right", key: "BottomRight", number: 3 }
        ]
        readonly property var overviewCorners: {
            const raw = pane.kwinValue("Effect-waveos_overview", "BorderActivate", "");
            return String(raw).split(",").filter(s => s.trim() !== "").map(s => Number(s));
        }
        function action(corner) {
            if (overviewCorners.indexOf(corner.number) >= 0)
                return "overview";
            return String(pane.kwinValue("ElectricBorders", corner.key, "None"));
        }
        function choose(corner, value) {
            const others = overviewCorners.filter(n => n !== corner.number);
            prefs.write(pane.kwin, "Effect-waveos_overview", "BorderActivate", (value === "overview" ? others.concat([corner.number]) : others).join(","));
            prefs.write(pane.kwin, "ElectricBorders", corner.key, value === "overview" ? "None" : value);
            prefs.reconfigureWindowManager();
        }

        contentItem: Column {
            spacing: Tokens.sheetLooks.spacing / 2

            Text {
                text: "Hot Corners"
                color: Tokens.colors.labelsPrimary
                font: Tokens.headlineRegular
            }
            Group {
                Repeater {
                    model: hotCorners.corners

                    Setting {
                        id: corner
                        required property var modelData
                        title: modelData.name
                        Picker {
                            choices: [
                                { name: "-", value: "None" },
                                { name: "Overview", value: "overview" },
                                { name: "Desktop", value: "ShowDesktop" },
                                { name: "Lock Screen", value: "LockScreen" }
                            ]
                            value: hotCorners.action(corner.modelData)
                            onChosen: value => hotCorners.choose(corner.modelData, value)
                        }
                    }
                }
            }
            PushButton {
                anchors.right: parent.right
                style: PushButton.Preferred
                text: "Done"
                onClicked: hotCorners.close()
            }
        }
    }
}
