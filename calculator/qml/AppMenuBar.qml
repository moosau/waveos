import QtQuick
import QtQuick.Templates as T
import Qt.labs.platform as Platform
import WaveOS.Design
import WaveOSCalculator

// Calculator's menus, for the menu bar along the top of the screen (published on the
// session bus, where WaveOS's shell reads it, as Files's): Calculator, Edit, View, Window
// and Help, ⌘ being Ctrl. The first menu, named as the app is, is the one under the app's
// name in the bar: the shell puts what is in it there, before its own Hide and Quit. What
// WaveOS's Calculator cannot do yet (RPN) is listed where it belongs and greyed out.
Platform.MenuBar {
    id: bar

    required property var host
    required property var calculator
    required property var prefs

    Platform.Menu {
        title: "Calculator"

        Platform.MenuItem { text: "About Calculator"; onTriggered: bar.aboutAlert.open() }
    }

    Platform.Menu {
        title: "Edit"

        // The keys pressed cannot be taken back, so these are there but cannot be used.
        Platform.MenuItem { text: "Undo"; shortcut: "Ctrl+Z"; enabled: false }
        Platform.MenuItem { text: "Redo"; shortcut: "Ctrl+Shift+Z"; enabled: false }
        Platform.MenuSeparator {}
        Platform.MenuItem {
            text: "Cut"
            shortcut: "Ctrl+X"
            onTriggered: {
                bar.host.copy();
                bar.host.press("clear");
            }
        }
        Platform.MenuItem { text: "Copy"; shortcut: "Ctrl+C"; onTriggered: bar.host.copy() }
        Platform.MenuItem { text: "Paste"; shortcut: "Ctrl+V"; onTriggered: bar.host.paste() }
        Platform.MenuItem { text: "Select All"; shortcut: "Ctrl+A"; enabled: false }
    }

    Platform.Menu {
        title: "View"

        // Chosen again, an entry that is ticked lost its tick: each sets it anew once it is chosen.
        Platform.MenuItem {
            text: "Basic"
            shortcut: "Ctrl+1"
            checkable: true
            checked: !bar.host.scientific && !bar.host.programmer
            onTriggered: { bar.host.setMode(Main.Basic); checked = Qt.binding(() => !bar.host.scientific && !bar.host.programmer); }
        }
        Platform.MenuItem {
            text: "Scientific"
            shortcut: "Ctrl+2"
            checkable: true
            checked: bar.host.scientific
            onTriggered: { bar.host.setMode(Main.Scientific); checked = Qt.binding(() => bar.host.scientific); }
        }
        Platform.MenuItem {
            text: "Programmer"
            shortcut: "Ctrl+3"
            checkable: true
            checked: bar.host.programmer
            onTriggered: { bar.host.setMode(Main.Programmer); checked = Qt.binding(() => bar.host.programmer); }
        }
        Platform.MenuSeparator {}
        Platform.MenuItem {
            text: bar.host.historyShown ? "Hide History" : "Show History"
            shortcut: "Ctrl+Shift+H"
            onTriggered: bar.prefs.historyShown = !bar.prefs.historyShown
        }
        Platform.MenuItem {
            text: "Convert"
            shortcut: "Ctrl+Alt+C"
            checkable: true
            // Programmer's whole numbers have no units.
            enabled: !bar.host.programmer
            checked: bar.host.converting
            onTriggered: {
                bar.host.toggleConvert();
                checked = Qt.binding(() => bar.host.converting);
            }
        }
        Platform.MenuItem { text: "RPN Mode"; shortcut: "Ctrl+R"; checkable: true; enabled: false }
    }

    Platform.Menu {
        title: "Window"

        Platform.MenuItem { text: "Minimize"; shortcut: "Ctrl+M"; onTriggered: bar.host.showMinimized() }
        // The window has one size for each keypad, so it cannot be zoomed.
        Platform.MenuItem { text: "Zoom"; enabled: false }
    }

    // Help, always the last menu: the menu bar puts its search field at the top (it finds
    // the other menus' entries), and the app's help after it. WaveOS has no help books, so
    // it says what an app with none says.
    Platform.Menu {
        title: "Help"

        Platform.MenuItem { text: "Calculator Help"; onTriggered: bar.helpAlert.open() }
    }

    // The window is small: these open in windows of their own, so they can be wider.
    property Alert helpAlert: Alert {
        parent: bar.host.contentItem
        popupType: T.Popup.Window
        title: "Help isn’t available for Calculator."
        buttons: ["OK"]
        defaultButton: 0
    }
    property Alert aboutAlert: Alert {
        parent: bar.host.contentItem
        popupType: T.Popup.Window
        iconSource: "image://icon/accessories-calculator"
        title: "Calculator"
        message: "Version " + Qt.application.version
        buttons: ["OK"]
        defaultButton: 0
    }
}
