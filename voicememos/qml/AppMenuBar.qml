import QtQuick
import QtQuick.Templates as T
import Qt.labs.platform as Platform
import WaveOS.Design
import WaveOSVoiceMemos

// Voice Memos' menus, for the menu bar along the top of the screen: Voice Memos, File,
// Edit, View, Window and Help, ⌘ being Ctrl.
Platform.MenuBar {
    id: bar

    required property var host
    // Bound rather than written in the entry, so that Close's is the first shortcut the app has.
    // Qt numbers the first -1, which its menu entries take for none: one that is disabled kept it,
    // had a second when it was enabled again, and every other press of its keys did nothing.
    readonly property string newKeys: "Ctrl+N"
    readonly property string duplicateKeys: "Ctrl+D"

    Platform.Menu {
        title: "Voice Memos"
        Platform.MenuItem { text: "About Voice Memos"; onTriggered: bar.aboutAlert.open() }
    }
    Platform.Menu {
        title: "File"
        Platform.MenuItem {
            text: VoiceMemos.recording ? "Stop Recording" : "New Recording"
            shortcut: bar.newKeys
            enabled: VoiceMemos.hasInput && !VoiceMemos.enhancing
            onTriggered: VoiceMemos.recording ? VoiceMemos.stopRecording() : bar.host.record()
        }
        Platform.MenuSeparator {}
        Platform.MenuItem {
            text: "Duplicate"
            shortcut: bar.duplicateKeys
            enabled: bar.host.selected !== null && !bar.host.inDeleted
            onTriggered: bar.host.select(VoiceMemos.duplicate(bar.host.selected.id))
        }
        Platform.MenuItem {
            text: "Rename"
            enabled: bar.host.selected !== null && !bar.host.inDeleted
            onTriggered: bar.host.renaming = true
        }
        Platform.MenuItem {
            text: "Show in Files"
            enabled: bar.host.selected !== null
            onTriggered: VoiceMemos.showInFiles(bar.host.selected.id)
        }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Close"; shortcut: "Ctrl+W"; onTriggered: bar.host.close() }
    }
    Platform.Menu {
        title: "Edit"
        Platform.MenuItem { text: "Undo"; shortcut: "Ctrl+Z"; enabled: false }
        Platform.MenuItem { text: "Redo"; shortcut: "Ctrl+Shift+Z"; enabled: false }
        Platform.MenuSeparator {}
        Platform.MenuItem {
            text: "Trim Recording"
            shortcut: "Ctrl+T"
            enabled: bar.host.selected !== null && !bar.host.inDeleted
            onTriggered: bar.host.startTrim()
        }
        Platform.MenuItem {
            text: "Noise Cancellation"
            checkable: true
            checked: VoiceMemos.noiseCancellation
            onTriggered: VoiceMemos.noiseCancellation = !VoiceMemos.noiseCancellation
        }
        Platform.MenuItem {
            text: bar.host.selected && bar.host.selected.favorite ? "Remove from Favorites" : "Add to Favorites"
            enabled: bar.host.selected !== null && !bar.host.inDeleted
            onTriggered: VoiceMemos.setFavorite(bar.host.selected.id, !bar.host.selected.favorite)
        }
        Platform.MenuItem {
            text: bar.host.inDeleted ? "Recover" : "Delete"
            shortcut: bar.host.inDeleted ? "" : "Delete"
            enabled: bar.host.selected !== null
            onTriggered: bar.host.inDeleted ? VoiceMemos.recover(bar.host.selected.id) : bar.host.removeSelected()
        }
    }
    Platform.Menu {
        title: "View"
        // (Space plays and pauses too, the window's own key.)
        Platform.MenuItem { text: "Play/Pause"; enabled: bar.host.selected !== null; onTriggered: bar.host.togglePlay() }
        Platform.MenuItem { text: "Skip Back 15 Seconds"; shortcut: "Ctrl+Left"; enabled: bar.host.selected !== null; onTriggered: bar.host.skip(-15000) }
        Platform.MenuItem { text: "Skip Forward 15 Seconds"; shortcut: "Ctrl+Right"; enabled: bar.host.selected !== null; onTriggered: bar.host.skip(15000) }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Show Sidebar"; shortcut: "Ctrl+Alt+S"; checkable: true; checked: bar.host.contentX > 0; onTriggered: bar.host.toggleSidebar() }
    }
    Platform.Menu {
        title: "Window"
        Platform.MenuItem { text: "Minimize"; shortcut: "Ctrl+M"; onTriggered: bar.host.showMinimized() }
        Platform.MenuItem { text: "Zoom"; onTriggered: bar.host.visibility === Window.Maximized ? bar.host.showNormal() : bar.host.showMaximized() }
    }
    Platform.Menu {
        title: "Help"
        Platform.MenuItem { text: "Voice Memos Help"; onTriggered: bar.helpAlert.open() }
    }

    property Alert helpAlert: Alert {
        parent: bar.host.contentItem
        popupType: T.Popup.Window
        title: "Help isn’t available for Voice Memos."
        buttons: ["OK"]
        defaultButton: 0
    }
    property Alert aboutAlert: Alert {
        parent: bar.host.contentItem
        popupType: T.Popup.Window
        iconSource: "image://icon/org.waveos.VoiceMemos"
        title: "Voice Memos"
        message: "Version " + Qt.application.version + "\nRecordings are saved as " + VoiceMemos.encoding + "."
        buttons: ["OK"]
        defaultButton: 0
    }
}
