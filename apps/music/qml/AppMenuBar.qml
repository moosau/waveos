pragma ComponentBehavior: Bound
import QtQuick
import Qt.labs.platform as Platform
import WaveOS.Design
import WaveOSMusic

// Music's menus, for the menu bar along the top of the screen: Music, File, Edit, Song,
// View, Controls, Window and Help (⌃ being Ctrl). What needs an online music service (a
// store, radio, a cloud library, a visualiser) is not listed.
Platform.MenuBar {
    id: bar

    required property var host

    readonly property var chosenPaths: host.chosenPaths
    readonly property bool hasChosen: chosenPaths.length > 0

    Platform.Menu {
        title: "Music"
        Platform.MenuItem { text: "About Music"; onTriggered: bar.aboutAlert.open() }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Settings…"; shortcut: "Ctrl+,"; onTriggered: bar.host.openSettings() }
    }

    Platform.Menu {
        title: "File"
        Platform.MenuItem { text: "New Playlist"; shortcut: "Ctrl+N"; onTriggered: bar.host.newPlaylist([]) }
        Platform.MenuItem {
            text: "New Playlist from Selection"
            shortcut: "Ctrl+Shift+N"
            enabled: bar.hasChosen
            onTriggered: bar.host.newPlaylist(bar.chosenPaths)
        }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Add to Library…"; shortcut: "Ctrl+O"; onTriggered: library.addChosen(false) }
        Platform.MenuItem { text: "Add Folder to Library…"; onTriggered: library.addChosen(true) }
        Platform.MenuSeparator {}
        Platform.MenuItem {
            text: "Show in Files"
            shortcut: "Ctrl+Shift+R"
            enabled: bar.chosenPaths.length === 1 || player.hasCurrent
            onTriggered: library.showInFiles(bar.chosenPaths.length === 1 ? bar.chosenPaths[0] : player.current.path)
        }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Close Window"; shortcut: "Ctrl+W"; onTriggered: bar.host.close() }
    }

    Platform.Menu {
        title: "Edit"
        Platform.MenuItem {
            text: "Select All"
            shortcut: "Ctrl+A"
            enabled: !bar.host.textFocus
            onTriggered: bar.host.selectAll()
        }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Find"; shortcut: "Ctrl+F"; onTriggered: bar.host.focusSearch() }
    }

    Platform.Menu {
        title: "Song"
        enabled: bar.hasChosen || player.hasCurrent
        Platform.MenuItem { text: "Play Next"; enabled: bar.hasChosen; onTriggered: player.playNext(bar.chosenPaths) }
        Platform.MenuItem { text: "Play Later"; enabled: bar.hasChosen; onTriggered: player.playLater(bar.chosenPaths) }
        Platform.MenuSeparator {}
        Platform.Menu {
            id: addTo
            title: "Add to Playlist"
            enabled: bar.hasChosen
            Platform.MenuItem { text: "New Playlist"; onTriggered: bar.host.newPlaylist(bar.chosenPaths) }
            Platform.MenuSeparator {}
            Instantiator {
                model: library.playlists
                delegate: Platform.MenuItem {
                    required property var modelData
                    text: modelData.name
                    onTriggered: library.addToPlaylist(modelData.id, bar.chosenPaths)
                }
                onObjectAdded: (index, object) => addTo.insertItem(index + 2, object)
                onObjectRemoved: (index, object) => addTo.removeItem(object)
            }
        }
        Platform.MenuSeparator {}
        Platform.MenuItem {
            text: "Favorite"
            enabled: bar.hasChosen
            onTriggered: library.setFavourite(bar.chosenPaths, true)
        }
        Platform.MenuItem {
            text: "Get Info"
            shortcut: "Ctrl+I"
            enabled: bar.chosenPaths.length === 1 || player.hasCurrent
            onTriggered: bar.host.songInfo(bar.chosenPaths.length === 1 ? bar.chosenPaths[0] : player.current.path)
        }
    }

    Platform.Menu {
        title: "View"
        Platform.MenuItem { text: "Recently Added"; onTriggered: bar.host.showPage("recent") }
        Platform.MenuItem { text: "Artists"; onTriggered: bar.host.showPage("artists") }
        Platform.MenuItem { text: "Albums"; onTriggered: bar.host.showPage("albums") }
        Platform.MenuItem { text: "Songs"; onTriggered: bar.host.showPage("songs") }
        Platform.MenuItem { text: "Genres"; onTriggered: bar.host.showPage("genres") }
        Platform.MenuSeparator {}
        Platform.MenuItem {
            text: bar.host.panel === "upNext" ? "Hide Playing Next" : "Show Playing Next"
            shortcut: "Ctrl+Alt+U"
            onTriggered: bar.host.togglePanel("upNext")
        }
        Platform.MenuItem {
            text: bar.host.panel === "lyrics" ? "Hide Lyrics" : "Show Lyrics"
            shortcut: "Ctrl+Alt+L"
            onTriggered: bar.host.togglePanel("lyrics")
        }
        Platform.MenuSeparator {}
        Platform.MenuItem {
            text: "Enter Full Screen"
            shortcut: "Ctrl+Meta+F"
            onTriggered: bar.host.visibility === Window.FullScreen ? bar.host.showNormal() : bar.host.showFullScreen()
        }
    }

    Platform.Menu {
        title: "Controls"
        Platform.MenuItem {
            text: player.playing ? "Pause" : "Play"
            enabled: player.hasCurrent || library.count > 0
            onTriggered: bar.host.playPause()
        }
        Platform.MenuItem { text: "Stop"; shortcut: "Ctrl+."; enabled: player.hasCurrent; onTriggered: player.stop() }
        Platform.MenuItem { text: "Next"; shortcut: "Ctrl+Right"; enabled: player.canGoNext; onTriggered: player.next() }
        Platform.MenuItem { text: "Previous"; shortcut: "Ctrl+Left"; enabled: player.hasCurrent; onTriggered: player.previous() }
        Platform.MenuItem { text: "Go to Current Song"; shortcut: "Ctrl+L"; enabled: player.hasCurrent; onTriggered: bar.host.goToCurrent() }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Increase Volume"; shortcut: "Ctrl+Up"; onTriggered: player.changeVolume(0.1) }
        Platform.MenuItem { text: "Decrease Volume"; shortcut: "Ctrl+Down"; onTriggered: player.changeVolume(-0.1) }
        Platform.MenuSeparator {}
        Platform.Menu {
            title: "Shuffle"
            Platform.MenuItem { text: "Shuffle"; checkable: true; checked: player.shuffle; onTriggered: player.shuffle = !player.shuffle }
        }
        Platform.Menu {
            title: "Repeat"
            // Chosen again, an entry that is ticked lost its tick: each sets it anew once it is chosen.
            Platform.MenuItem { text: "Off"; checkable: true; checked: player.repeat === 0; onTriggered: { player.repeat = 0; checked = Qt.binding(() => player.repeat === 0); } }
            Platform.MenuItem { text: "All"; checkable: true; checked: player.repeat === 1; onTriggered: { player.repeat = 1; checked = Qt.binding(() => player.repeat === 1); } }
            Platform.MenuItem { text: "One"; checkable: true; checked: player.repeat === 2; onTriggered: { player.repeat = 2; checked = Qt.binding(() => player.repeat === 2); } }
        }
    }

    Platform.Menu {
        title: "Window"
        Platform.MenuItem { text: "Minimize"; shortcut: "Ctrl+M"; onTriggered: bar.host.showMinimized() }
        Platform.MenuItem {
            text: "Zoom"
            onTriggered: bar.host.visibility === Window.Maximized ? bar.host.showNormal() : bar.host.showMaximized()
        }
    }

    Platform.Menu {
        title: "Help"
        Platform.MenuItem { text: "Music Help"; onTriggered: bar.helpAlert.open() }
    }

    property Alert helpAlert: Alert {
        parent: bar.host.contentItem
        title: "Help isn't available for Music."
        buttons: ["OK"]
    }
    property Alert aboutAlert: Alert {
        parent: bar.host.contentItem
        iconSource: "image://icon/org.waveos.Music"
        title: "Music"
        message: "Version " + Qt.application.version
        buttons: ["OK"]
    }
}
