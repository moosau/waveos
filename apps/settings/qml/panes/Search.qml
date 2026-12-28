import QtQuick
import WaveOS.Design
import WaveOSSettings

// Search, as WaveOS has it: what it is for in a box at the top; whether a search looks
// inside files as well as at their names; whether it keeps Search History; then, each
// with a switch, what a search of everything lists: Results from Apps (the apps it
// answers from, with their own icons), Results from System, and Results from Clipboard.
// The shell reads them from waveosshellrc as they change; Search's own modes
// (Applications, Files, Actions, Clipboard) still list their kind. The apps that have no
// part in WaveOS's Search are left out.
Pane {
    id: pane
    title: "Search"

    readonly property string file: ShellSettings.file

    // A switch for one kind of result.
    component Kind: Setting {
        required property string key
        Switch {
            controlSize: Look.switchSize
            checked: prefs.revision >= 0 && prefs.read(pane.file, "Search", key, true) === true
            onToggled: prefs.write(pane.file, "Search", key, checked)
        }
    }

    Group {
        PaneHeader {
            title: "Search"
            description: "Search helps you quickly find apps, files and settings on your computer, work out sums, and do things without leaving the keyboard."
            iconSource: "qrc:/symbols/magnifier.svg"
        }
    }

    Group {
        Setting {
            title: "Search inside files"
            subtitle: "Search looks through the text of documents and code in your home folder, as well as their names."
            Switch {
                controlSize: Look.switchSize
                checked: prefs.revision >= 0 && prefs.read(pane.file, "Search", "SearchContents", true) === true
                onToggled: prefs.write(pane.file, "Search", "SearchContents", checked)
            }
        }
    }

    Group {
        Setting {
            title: "Search History"
            subtitle: "The apps you opened from Search, which it suggests first."
            PushButton {
                text: "Delete Search History…"
                onClicked: prefs.write(pane.file, "Search", "HistoryCleared", new Date().toISOString())
            }
        }
    }

    Group {
        Setting {
            title: "Results from Apps"
            subtitle: "Allows answers from these apps to appear in Search."
        }
        Kind {
            key: "Calculator"
            title: "Calculator"
            appIcon: "image://icon/" + (applications.info("org.waveos.Calculator").icon || "accessories-calculator")
        }
        Kind {
            key: "Settings"
            title: "Settings"
            appIcon: "image://icon/" + (applications.info("waveos-settings").icon || "preferences-system")
        }
    }

    Group {
        Setting {
            title: "Results from System"
            subtitle: "Allows items and their content to appear in Search."
        }
        Kind {
            key: "Apps"
            title: "Apps"
        }
        Kind {
            key: "Files"
            title: "Files and Folders"
        }
        Kind {
            key: "Windows"
            title: "Windows"
        }
        Kind {
            key: "Actions"
            title: "Actions"
        }
    }

    Group {
        Kind {
            key: "Clipboard"
            title: "Results from Clipboard"
            subtitle: "Allow Search to find and show items you've copied to your clipboard. Personal and sensitive information may appear in search results."
        }
        Setting {
            title: ""
            PushButton {
                text: "Clear Clipboard History"
                onClicked: prefs.write(pane.file, "Search", "ClipboardCleared", new Date().toISOString())
            }
        }
    }

    Footer {
        help: "Turn off what you don't want Search to list. Files are found by their names in your home folder, and by what they say inside when Search inside files is on; with it off, only names are searched and the computer does not read their contents. Press Super and Space to open Search."
    }
}
