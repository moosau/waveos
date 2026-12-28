pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSPhotos

Item {
    id: toolbar
    required property var host
    required property Item viewer
    required property Item grid
    readonly property var photos: host.photos
    signal returnFocus()

    function focusSearch() {
        searchField.forceActiveFocus();
    }

    width: parent.width
    height: Look.toolbarHeight

    readonly property real middle: Look.toolbarCentre

    // Without the sidebar the traffic lights come here.
    WindowControls {
        id: lights
        visible: !toolbar.host.sidebarShown || toolbar.host.editing
        x: WindowMetrics.controlsInset
        y: toolbar.middle - height / 2
    }

    Row {
        id: leading
        x: lights.visible ? lights.x + lights.width + 16 : Look.titleGap
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: toolbar.middle - toolbar.height / 2
        spacing: Look.toolbarSpacing

        SidebarToggle {
            visible: !toolbar.host.sidebarShown && !toolbar.host.editing
            shown: false
            shortcutText: "⌃⌥S"
            onToggleRequested: toolbar.host.sidebarShown = true
        }
        ToolbarButton {
            Accessible.name: qsTr("Back to Library")
            visible: toolbar.host.shownRow >= 0 && !toolbar.host.editing
            controlSize: Design.XL
            glyph: "chevronLeft"
            onClicked: toolbar.host.closeViewer()
        }
        ToolbarButton {
            visible: toolbar.host.editing
            controlSize: Design.XL
            text: "Revert to Original"
            enabled: editor.edited
            onClicked: editor.revertToOriginal()
        }
        TitleBlock {
            visible: !toolbar.host.editing
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(60, trailing.x - leading.x - Look.toolbarSpacing * 3 - (toolbar.host.shownRow >= 0 ? 50 : 0))
            title: toolbar.host.shownRow >= 0 ? (toolbar.viewer.info.shortDay || "") : toolbar.host.collectionTitle
            subtitle: {
                if (toolbar.host.shownRow >= 0)
                    return toolbar.viewer.info.timeText || "";
                if (toolbar.host.collection === "deleted")
                    return photos.count > 0 ? "Items are deleted after 30 days" : "";
                if (library.scanning && library.scanned > 0)
                    return "Updating library… " + library.scanned.toLocaleString(Qt.locale(), "f", 0);
                const g = toolbar.grid;
                if (g && photos.count > 0)
                    return photos.rangeOf(g.firstVisible, g.lastVisible);
                return photos.rangeText;
            }
        }
    }

    // The edit tabs, in the middle.
    SegmentedControl {
        visible: toolbar.host.editing
        anchors.horizontalCenter: parent.horizontalCenter
        y: toolbar.middle - height / 2
        toolbar: true
        controlSize: Design.Large
        model: ["Adjust", "Filters", "Crop"]
        currentIndex: ["adjust", "filters", "crop"].indexOf(toolbar.host.editMode)
        onActivated: (index) => toolbar.host.editMode = ["adjust", "filters", "crop"][index]
    }

    Row {
        id: trailing
        anchors.right: parent.right
        anchors.rightMargin: Look.toolbarEnd
        y: toolbar.middle - height / 2
        spacing: toolbar.width >= Look.groupSpacingFrom ? Look.groupSpacing : Look.toolbarSpacing
        layoutDirection: Qt.LeftToRight

        // Zoom, in the grid.
        ToolbarGroup {
            visible: !toolbar.host.editing && toolbar.host.shownRow < 0 && !toolbar.host.showingGroups
            controlSize: Design.XL
            divided: true
            ToolbarButton {
                Accessible.name: qsTr("Zoom Out")
                controlSize: Design.XL
                icon.source: Look.sym("photos-minus")
                enabled: toolbar.host.zoomIndex < Look.zoomColumns.length - 1
                onClicked: toolbar.host.zoomBy(1)
            }
            ToolbarButton {
                Accessible.name: qsTr("Zoom In")
                controlSize: Design.XL
                icon.source: Look.sym("photos-plus")
                enabled: toolbar.host.zoomIndex > 0
                onClicked: toolbar.host.zoomBy(-1)
            }
        }
        // Library's Years, Months and All Photos.
        SegmentedControl {
            visible: !toolbar.host.editing && toolbar.host.shownRow < 0 && toolbar.host.collection === "library"
            toolbar: true
            controlSize: Design.Large
            width: toolbar.width >= Look.groupSpacingFrom ? Look.viewsWidth : implicitWidth
            model: ["Years", "Months", "All Photos"]
            currentIndex: ["years", "months", "all"].indexOf(toolbar.host.view)
            onActivated: (index) => toolbar.host.showView(["years", "months", "all"][index])
        }
        // Recently Deleted's own: Recover and Delete what is chosen, or all.
        ToolbarButton {
            visible: toolbar.host.collection === "deleted" && toolbar.host.shownRow < 0
            controlSize: Design.XL
            text: photos.selectionCount > 0 ? "Recover " + photos.selectionCount : "Recover All"
            enabled: photos.count > 0
            onClicked: library.recover(photos.selectionCount > 0 ? photos.selectedPaths()
                                       : Array.from({ length: photos.count }, (_, i) => photos.pathAt(i)))
        }
        ToolbarButton {
            visible: toolbar.host.collection === "deleted" && toolbar.host.shownRow < 0
            controlSize: Design.XL
            text: photos.selectionCount > 0 ? "Delete " + photos.selectionCount : "Delete All"
            enabled: photos.count > 0
            onClicked: {
                if (photos.selectionCount === 0)
                    photos.selectAll();
                toolbar.host.deleteTargets();
            }
        }
        // Whole pictures or squares, Filter and More.
        ToolbarGroup {
            visible: !toolbar.host.editing && toolbar.host.shownRow < 0 && toolbar.host.collection !== "deleted"
            controlSize: Design.XL
            ToolbarButton {
                Accessible.name: qsTr("Toggle Square Grid")
                controlSize: Design.XL
                icon.source: Look.sym("photos-aspect")
                enabled: photos.count > 0 && !toolbar.host.showingGroups
                onClicked: toolbar.host.squareGrid = !toolbar.host.squareGrid
                ToolTip { text: toolbar.host.squareGrid ? "Aspect Ratio Grid" : "Square Grid"; visible: parent.hovered }
            }
            ToolbarButton {
                Accessible.name: qsTr("Filter Photos")
                id: filterButton
                controlSize: Design.XL
                icon.source: Look.sym("photos-filter")
                checked: photos.filter !== "all"
                onClicked: filterMenu.popup(filterButton, 0, filterButton.height + 6)
                ToolTip { text: "Filter"; visible: parent.hovered && !filterMenu.visible }
            }
            ToolbarButton {
                Accessible.name: qsTr("More Actions")
                id: moreButton
                controlSize: Design.XL
                icon.source: Look.sym("photos-more")
                onClicked: moreMenu.popup(moreButton, 0, moreButton.height + 6)
            }
        }
        // Info, Share, Favorite and Rotate.
        ToolbarGroup {
            visible: !toolbar.host.editing && toolbar.host.collection !== "deleted"
            controlSize: Design.XL
            ToolbarButton {
                Accessible.name: qsTr("Photo Information")
                controlSize: Design.XL
                icon.source: Look.sym("photos-info")
                checked: toolbar.host.infoShown
                onClicked: toolbar.host.toggleInfo()
            }
            ToolbarButton {
                Accessible.name: qsTr("Share")
                id: shareButton
                controlSize: Design.XL
                icon.source: Look.sym("share")
                enabled: toolbar.host.targetList.length > 0
                onClicked: shareMenu.popup(shareButton, 0, shareButton.height + 6)
            }
            ToolbarButton {
                Accessible.name: photos.allFavourite(toolbar.host.targetList) ? qsTr("Remove from Favorites") : qsTr("Add to Favorites")
                controlSize: Design.XL
                icon.source: Look.sym(photos.allFavourite(toolbar.host.targetList) ? "photos-heart-fill" : "photos-heart")
                enabled: toolbar.host.targetList.length > 0
                onClicked: toolbar.host.toggleFavourite()
            }
            ToolbarButton {
                Accessible.name: qsTr("Rotate Left")
                controlSize: Design.XL
                icon.source: Look.sym("rotate-left")
                enabled: toolbar.host.targetList.length > 0 && !toolbar.host.targetIsVideo()
                onClicked: toolbar.host.rotateTargets(-90)
            }
        }
        // Edit, on a photo open.
        ToolbarButton {
            visible: toolbar.host.shownRow >= 0 && !toolbar.host.editing && toolbar.host.collection !== "deleted"
            controlSize: Design.XL
            text: "Edit"
            enabled: !toolbar.viewer.isVideo
            onClicked: toolbar.host.startEdit()
        }
        // Done, while editing.
        PushButton {
            visible: toolbar.host.editing
            controlSize: Design.Large
            style: PushButton.Preferred
            text: "Done"
            onClicked: toolbar.host.finishEdit(true)
        }
        // Search: a round button that opens into a field.
        Item {
            visible: !toolbar.host.editing && toolbar.host.shownRow < 0
            width: toolbar.host.searchOpen ? 220 : searchButton.width
            height: searchButton.height
            Behavior on width { NumberAnimation { duration: Motion.control; easing.type: Motion.outCubic } }
            ToolbarButton {
                Accessible.name: qsTr("Search Photos")
                id: searchButton
                visible: !toolbar.host.searchOpen
                controlSize: Design.XL
                width: height
                icon.source: Look.sym("magnifier")
                onClicked: toolbar.host.focusSearch()
            }
            SearchField {
                id: searchField
                visible: toolbar.host.searchOpen
                anchors.fill: parent
                toolbar: true
                controlSize: Design.Large
                placeholderText: "Search"
                onTextChanged: photos.search = text
                onCleared: {
                    photos.search = "";
                    toolbar.host.searchOpen = false;
                    toolbar.returnFocus();
                }
                // As macOS: the first Escape empties the field, a second
                // closes the search and returns to the library.
                Keys.onEscapePressed: {
                    if (text.length > 0) {
                        clear();
                    } else {
                        toolbar.host.searchOpen = false;
                        toolbar.returnFocus();
                    }
                }
                onActiveFocusChanged: if (!activeFocus && text === "") toolbar.host.searchOpen = false
            }
        }
    }

    Menu {
        id: filterMenu
        popupType: T.Popup.Window
        MenuItem { text: "All Items"; checkable: true; checked: photos.filter === "all"; onTriggered: photos.filter = "all" }
        MenuSeparator {}
        MenuItem { text: "Favorites"; checkable: true; checked: photos.filter === "favourites"; onTriggered: photos.filter = "favourites" }
        MenuItem { text: "Edited"; checkable: true; checked: photos.filter === "edited"; onTriggered: photos.filter = "edited" }
        MenuItem { text: "Photos"; checkable: true; checked: photos.filter === "photos"; onTriggered: photos.filter = "photos" }
        MenuItem { text: "Videos"; checkable: true; checked: photos.filter === "videos"; onTriggered: photos.filter = "videos" }
    }
    Menu {
        id: moreMenu
        popupType: T.Popup.Window
        MenuItem { text: "Import…"; onTriggered: toolbar.host.importItems(false) }
        MenuItem { text: "New Album"; onTriggered: toolbar.host.newAlbum(false) }
        MenuItem { text: "New Album with Selection"; enabled: photos.selectionCount > 0; onTriggered: toolbar.host.newAlbum(true) }
        MenuSeparator {}
        MenuItem { text: "Play Slideshow"; enabled: photos.count > 0; onTriggered: toolbar.host.playSlideshow() }
        MenuItem {
            text: "Remove from Album"
            visible: toolbar.host.collection.startsWith("album:")
            enabled: photos.selectionCount > 0
            onTriggered: toolbar.host.removeFromAlbum()
        }
        MenuSeparator {}
        MenuItem { text: "Select All"; enabled: photos.count > 0; onTriggered: photos.selectAll() }
    }
    Menu {
        id: shareMenu
        popupType: T.Popup.Window
        MenuItem { text: "Copy"; onTriggered: library.copyToClipboard(toolbar.host.targets()) }
        MenuItem { text: "Export…"; onTriggered: library.exportChosen(toolbar.host.targets(), false) }
        MenuSeparator {}
        MenuItem { text: "Show in Files"; enabled: toolbar.host.targetList.length === 1; onTriggered: library.showInFiles(toolbar.host.targets()[0]) }
        MenuItem {
            text: "Open in Preview"
            enabled: toolbar.host.targetList.length === 1 && !toolbar.host.targetIsVideo()
            onTriggered: library.openWith(toolbar.host.targets()[0], "waveos-preview")
        }
        MenuItem {
            text: "Set Desktop Picture"
            enabled: toolbar.host.targetList.length === 1 && !toolbar.host.targetIsVideo()
            onTriggered: library.setDesktopPicture(toolbar.host.targets()[0])
        }
    }
}
