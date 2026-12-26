import QtQuick
import QtQuick.Templates as T
import Qt.labs.platform as Platform
import WaveOS.Design
import WaveOSWeather

// Weather's menus, for the menu bar along the top of the screen: Weather, Edit, View,
// Window and Help, as WaveOS's Weather has them, ⌘ being Ctrl. View has the units
// (WaveOS's Weather keeps them in its Settings; here they are where they can be reached).
Platform.MenuBar {
    id: bar

    required property var host

    Platform.Menu {
        title: "Weather"

        Platform.MenuItem { text: "About Weather"; onTriggered: bar.aboutAlert.open() }
    }

    Platform.Menu {
        title: "File"

        Platform.MenuItem {
            text: "Find a City"
            shortcut: "Ctrl+F"
            onTriggered: bar.host.findCity()
        }
        Platform.MenuItem {
            text: "Add to My Cities"
            enabled: bar.host.previewing
            onTriggered: bar.host.addPreview()
        }
        Platform.MenuItem {
            text: "Delete City"
            enabled: !bar.host.previewing && bar.host.shownKey !== "here"
            onTriggered: bar.host.removePlace(bar.host.shownKey)
        }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Close"; shortcut: "Ctrl+W"; onTriggered: bar.host.close() }
    }

    Platform.Menu {
        title: "Edit"

        Platform.MenuItem { text: "Undo"; shortcut: "Ctrl+Z"; enabled: false }
        Platform.MenuItem { text: "Redo"; shortcut: "Ctrl+Shift+Z"; enabled: false }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Cut"; shortcut: "Ctrl+X"; enabled: false }
        Platform.MenuItem { text: "Copy"; shortcut: "Ctrl+C"; enabled: false }
        Platform.MenuItem { text: "Paste"; shortcut: "Ctrl+V"; enabled: false }
        Platform.MenuItem { text: "Select All"; shortcut: "Ctrl+A"; enabled: false }
    }

    Platform.Menu {
        title: "View"

        Platform.MenuItem {
            text: bar.host.sidebarShown ? "Hide Sidebar" : "Show Sidebar"
            shortcut: "Ctrl+Alt+S"
            onTriggered: bar.host.toggleSidebar()
        }
        Platform.MenuSeparator {}
        // Chosen again, an entry that is ticked lost its tick: each sets it anew once it is chosen.
        Platform.MenuItem {
            text: "Celsius"
            checkable: true
            checked: !bar.host.fahrenheit
            onTriggered: { bar.host.setFahrenheit(false); checked = Qt.binding(() => !bar.host.fahrenheit); }
        }
        Platform.MenuItem {
            text: "Fahrenheit"
            checkable: true
            checked: bar.host.fahrenheit
            onTriggered: { bar.host.setFahrenheit(true); checked = Qt.binding(() => bar.host.fahrenheit); }
        }
        Platform.MenuSeparator {}
        Platform.MenuItem {
            text: "Refresh"
            shortcut: "Ctrl+R"
            onTriggered: bar.host.refreshAll(true)
        }
    }

    Platform.Menu {
        title: "Window"

        Platform.MenuItem { text: "Minimize"; shortcut: "Ctrl+M"; onTriggered: bar.host.showMinimized() }
        Platform.MenuItem { text: "Zoom"; onTriggered: bar.host.toggleZoom() }
    }

    Platform.Menu {
        title: "Help"

        Platform.MenuItem { text: "Weather Help"; onTriggered: bar.helpAlert.open() }
    }

    property Alert helpAlert: Alert {
        parent: bar.host.contentItem
        popupType: T.Popup.Window
        title: "Help isn’t available for Weather."
        buttons: ["OK"]
        defaultButton: 0
    }
    property Alert aboutAlert: Alert {
        parent: bar.host.contentItem
        popupType: T.Popup.Window
        iconSource: "image://icon/org.waveos.Weather"
        title: "Weather"
        message: "Version " + Qt.application.version + "\nWeather data from Open-Meteo.com (CC BY 4.0)."
        buttons: ["OK"]
        defaultButton: 0
    }
}
