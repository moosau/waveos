pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import Qt.labs.platform as Platform
import WaveOS.Design
import WaveOSPhotos

// Photos' menus, for the menu bar along the top of the screen: Photos, File, Edit, Image,
// View, Window and Help, as WaveOS's Photos has them (⌃ being Ctrl). The first is the one
// under the app's name. What WaveOS's Photos cannot do is not listed.
Platform.MenuBar {
    id: bar

    required property var host

    readonly property int targetCount: host.targets().length
    readonly property bool inDeleted: host.collection === "deleted"
    readonly property string itemsWord: targetCount === 1 ? "1 Item" : targetCount + " Items"

    Platform.Menu {
        title: "Photos"
        Platform.MenuItem { text: "About Photos"; onTriggered: bar.aboutAlert.open() }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Settings…"; shortcut: "Ctrl+,"; onTriggered: bar.host.openSettings() }
    }

    Platform.Menu {
        title: "File"
        Platform.MenuItem { text: "New Album"; shortcut: "Ctrl+N"; onTriggered: bar.host.newAlbum(false) }
        Platform.MenuItem {
            text: "New Album with Selection"
            shortcut: "Ctrl+Shift+N"
            enabled: bar.host.photos.selectionCount > 0 && !bar.inDeleted
            onTriggered: bar.host.newAlbum(true)
        }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Import…"; shortcut: "Ctrl+Shift+I"; onTriggered: bar.host.importItems(false) }
        Platform.MenuItem { text: "Import Folder…"; onTriggered: bar.host.importItems(true) }
        Platform.Menu {
            title: "Export"
            enabled: bar.targetCount > 0 && !bar.inDeleted
            Platform.MenuItem {
                text: "Export " + bar.itemsWord + "…"
                shortcut: "Ctrl+Shift+E"
                onTriggered: library.exportChosen(bar.host.targets(), false)
            }
            Platform.MenuItem {
                text: "Export Unmodified Original" + (bar.targetCount === 1 ? "" : "s") + "…"
                onTriggered: library.exportChosen(bar.host.targets(), true)
            }
        }
        Platform.MenuSeparator {}
        Platform.MenuItem {
            text: "Play Slideshow"
            enabled: bar.host.photos.count > 0
            onTriggered: bar.host.playSlideshow()
        }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Close Window"; shortcut: "Ctrl+W"; onTriggered: bar.host.close() }
    }

    Platform.Menu {
        title: "Edit"
        Platform.MenuItem {
            text: "Undo"
            shortcut: "Ctrl+Z"
            enabled: bar.host.editing
            onTriggered: editor.undo()
        }
        Platform.MenuSeparator {}
        Platform.MenuItem {
            text: "Copy"
            shortcut: "Ctrl+C"
            enabled: bar.targetCount > 0 && !bar.host.textFocus
            onTriggered: library.copyToClipboard(bar.host.targets())
        }
        Platform.MenuItem {
            text: bar.inDeleted ? "Delete " + bar.itemsWord : "Delete " + bar.itemsWord
            enabled: bar.targetCount > 0
            onTriggered: bar.host.deleteTargets()
        }
        Platform.MenuItem {
            text: "Recover " + bar.itemsWord
            visible: bar.inDeleted
            enabled: bar.targetCount > 0
            onTriggered: library.recover(bar.host.targets())
        }
        Platform.MenuSeparator {}
        Platform.MenuItem {
            text: "Select All"
            shortcut: "Ctrl+A"
            enabled: !bar.host.textFocus && bar.host.shownRow < 0
            onTriggered: bar.host.photos.selectAll()
        }
        Platform.MenuItem {
            text: "Deselect All"
            shortcut: "Ctrl+Shift+A"
            enabled: bar.host.photos.selectionCount > 0
            onTriggered: bar.host.photos.clearSelection()
        }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Find"; shortcut: "Ctrl+F"; onTriggered: bar.host.focusSearch() }
    }

    Platform.Menu {
        title: "Image"
        enabled: !bar.inDeleted
        Platform.MenuItem {
            text: "Show Edit Tools"
            enabled: bar.targetCount === 1 && !bar.host.editing && !bar.host.targetIsVideo()
            onTriggered: bar.host.startEdit()
        }
        Platform.MenuSeparator {}
        Platform.MenuItem {
            text: "Rotate Clockwise"
            shortcut: "Ctrl+R"
            enabled: bar.targetCount > 0
            onTriggered: bar.host.rotateTargets(90)
        }
        Platform.MenuItem {
            text: "Rotate Counterclockwise"
            shortcut: "Ctrl+Alt+R"
            enabled: bar.targetCount > 0
            onTriggered: bar.host.rotateTargets(-90)
        }
        Platform.MenuItem {
            text: bar.host.photos.allFavourite(bar.host.targets()) ? "Unfavorite" : "Favorite"
            enabled: bar.targetCount > 0
            onTriggered: bar.host.toggleFavourite()
        }
        Platform.MenuSeparator {}
        Platform.MenuItem {
            text: "Duplicate " + bar.itemsWord
            shortcut: "Ctrl+D"
            enabled: bar.targetCount > 0
            onTriggered: library.duplicate(bar.host.targets())
        }
        Platform.MenuItem {
            text: "Revert to Original"
            enabled: bar.targetCount > 0
            onTriggered: library.revert(bar.host.targets())
        }
        Platform.MenuSeparator {}
        Platform.Menu {
            id: addTo
            title: "Add to"
            enabled: bar.targetCount > 0
            Platform.MenuItem { text: "New Album…"; onTriggered: bar.host.newAlbum(true) }
            Platform.MenuSeparator {}
            Instantiator {
                model: library.albums
                delegate: Platform.MenuItem {
                    required property var modelData
                    text: modelData.name
                    onTriggered: library.addToAlbum(modelData.id, bar.host.targets())
                }
                onObjectAdded: (index, object) => addTo.insertItem(index + 2, object)
                onObjectRemoved: (index, object) => addTo.removeItem(object)
            }
        }
        Platform.MenuItem {
            text: "Remove from Album"
            visible: bar.host.collection.startsWith("album:")
            enabled: bar.targetCount > 0
            onTriggered: bar.host.removeFromAlbum()
        }
        Platform.MenuSeparator {}
        Platform.MenuItem {
            text: "Show in Files"
            enabled: bar.targetCount === 1
            onTriggered: library.showInFiles(bar.host.targets()[0])
        }
        Platform.MenuItem {
            text: "Open in Preview"
            enabled: bar.targetCount === 1 && !bar.host.targetIsVideo()
            onTriggered: library.openWith(bar.host.targets()[0], "waveos-preview")
        }
        Platform.MenuItem {
            text: "Set Desktop Picture"
            enabled: bar.targetCount === 1 && !bar.host.targetIsVideo()
            onTriggered: library.setDesktopPicture(bar.host.targets()[0])
        }
        Platform.MenuSeparator {}
        Platform.MenuItem {
            text: "Get Info"
            shortcut: "Ctrl+I"
            onTriggered: bar.host.toggleInfo()
        }
    }

    Platform.Menu {
        title: "View"
        // Chosen again, an entry that is ticked lost its tick: each sets it anew once it is chosen.
        Platform.MenuItem {
            text: "Years"
            checkable: true
            checked: bar.host.collection === "library" && bar.host.view === "years"
            onTriggered: { bar.host.showView("years"); checked = Qt.binding(() => bar.host.collection === "library" && bar.host.view === "years"); }
        }
        Platform.MenuItem {
            text: "Months"
            checkable: true
            checked: bar.host.collection === "library" && bar.host.view === "months"
            onTriggered: { bar.host.showView("months"); checked = Qt.binding(() => bar.host.collection === "library" && bar.host.view === "months"); }
        }
        Platform.MenuItem {
            text: "All Photos"
            checkable: true
            checked: bar.host.collection === "library" && bar.host.view === "all"
            onTriggered: { bar.host.showView("all"); checked = Qt.binding(() => bar.host.collection === "library" && bar.host.view === "all"); }
        }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Zoom In"; shortcut: "Ctrl+="; onTriggered: bar.host.zoomBy(-1) }
        Platform.MenuItem { text: "Zoom Out"; shortcut: "Ctrl+-"; onTriggered: bar.host.zoomBy(1) }
        Platform.MenuItem {
            text: "Actual Size"
            enabled: bar.host.shownRow >= 0
            onTriggered: bar.host.actualSize()
        }
        Platform.MenuSeparator {}
        Platform.Menu {
            title: "Filter By"
            // Chosen again, an entry that is ticked lost its tick: each sets it anew once it is chosen.
            Platform.MenuItem { text: "All Items"; checkable: true; checked: bar.host.photos.filter === "all"; onTriggered: { bar.host.photos.filter = "all"; checked = Qt.binding(() => bar.host.photos.filter === "all"); } }
            Platform.MenuItem { text: "Favorites"; checkable: true; checked: bar.host.photos.filter === "favourites"; onTriggered: { bar.host.photos.filter = "favourites"; checked = Qt.binding(() => bar.host.photos.filter === "favourites"); } }
            Platform.MenuItem { text: "Edited"; checkable: true; checked: bar.host.photos.filter === "edited"; onTriggered: { bar.host.photos.filter = "edited"; checked = Qt.binding(() => bar.host.photos.filter === "edited"); } }
            Platform.MenuItem { text: "Photos"; checkable: true; checked: bar.host.photos.filter === "photos"; onTriggered: { bar.host.photos.filter = "photos"; checked = Qt.binding(() => bar.host.photos.filter === "photos"); } }
            Platform.MenuItem { text: "Videos"; checkable: true; checked: bar.host.photos.filter === "videos"; onTriggered: { bar.host.photos.filter = "videos"; checked = Qt.binding(() => bar.host.photos.filter === "videos"); } }
        }
        Platform.MenuItem {
            text: bar.host.squareGrid ? "Aspect Ratio Grid" : "Square Grid"
            onTriggered: bar.host.squareGrid = !bar.host.squareGrid
        }
        Platform.MenuSeparator {}
        Platform.MenuItem {
            text: bar.host.sidebarShown ? "Hide Sidebar" : "Show Sidebar"
            shortcut: "Ctrl+Alt+S"
            onTriggered: bar.host.sidebarShown = !bar.host.sidebarShown
        }
        Platform.MenuItem {
            text: "Enter Full Screen"
            shortcut: "Ctrl+Meta+F"
            onTriggered: bar.host.visibility === Window.FullScreen ? bar.host.showNormal() : bar.host.showFullScreen()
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
        Platform.MenuItem { text: "Photos Help"; onTriggered: bar.helpAlert.open() }
    }

    property Alert helpAlert: Alert {
        parent: bar.host.contentItem
        title: "Help isn't available for Photos."
        buttons: ["OK"]
    }
    property Alert aboutAlert: Alert {
        parent: bar.host.contentItem
        iconSource: "image://icon/org.waveos.Photos"
        title: "Photos"
        message: "Version " + Qt.application.version
        buttons: ["OK"]
    }
}
