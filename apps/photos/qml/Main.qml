pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSPhotos

// Photos' window, as WaveOS's: the design system's sidebar at the left, and the
// collection chosen filling the rest under a toolbar of glass that floats over it, the
// pictures scrolling under it blurred. The toolbar has the
// collection's name and the time it spans, zoom, Years, Months and All Photos (in Library),
// the grid's shape, Filter and More, then Info, Share, Favorite and Rotate, and Search. A photo
// opens in the window, and Edit shows its tools there. The window draws its own frame.
Window {
    id: window

    width: Math.min(Look.windowWidth, Screen.desktopAvailableWidth)
    height: Math.min(Look.windowHeight, Screen.desktopAvailableHeight)
    minimumWidth: Look.windowMinimumWidth
    minimumHeight: Look.windowMinimumHeight
    visible: true
    title: "Photos"
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"

    // ---- where the window is ---------------------------------------------------------

    property string collection: "library"
    // Library's view: "years", "months" or "all".
    property string view: "all"
    property int zoomIndex: Look.defaultZoom
    property bool squareGrid: false
    property bool sidebarShown: true
    // The photo open in the window (a row of `photos`), or -1 for the grid.
    property int shownRow: -1
    property bool editing: false
    property string editMode: "adjust"
    property bool infoShown: false
    property bool searchOpen: false

    readonly property alias photos: photoModel
    readonly property int columns: Look.zoomColumns[zoomIndex]
    readonly property bool showingGroups: collection === "library" && view !== "all" && shownRow < 0 && photos.search === ""
    readonly property real contentX: sidebarShown ? Look.sidebarWidth : 0
    readonly property bool textFocus: activeFocusItem !== null && activeFocusItem.hasOwnProperty("cursorPosition")
    // What the menus and buttons act on: the photo open, or the photos selected.
    readonly property var targetList: {
        photos.selectionCount;
        library.revision;
        return photos.targetPaths(shownRow);
    }
    function targets() {
        return targetList;
    }
    function targetIsVideo() {
        if (shownRow >= 0)
            return photos.get(shownRow).video === true;
        const t = targetList;
        return t.length === 1 && photos.get(photos.rowOf(t[0])).video === true;
    }

    readonly property string collectionTitle: {
        if (collection.startsWith("album:")) {
            library.albums;
            return library.albumName(Number(collection.slice(6)));
        }
        return {
            library: "Library", favourites: "Favorites", videos: "Videos", screenshots: "Screenshots",
            screenRecordings: "Screen Recordings", animated: "Animated", raw: "RAW", panoramas: "Panoramas",
            imports: "Imports", deleted: "Recently Deleted"
        }[collection] || "";
    }

    // The app's library (a context property), under a name the model's own does not hide.
    readonly property Library theLibrary: library
    PhotoModel {
        id: photoModel
        library: window.theLibrary
        collection: window.collection
    }

    function choose(key) {
        closeViewer();
        searchOpen = false;
        photos.search = "";
        collection = key;
        Qt.callLater(scrollToEnd);
    }
    function showView(v) {
        if (collection !== "library")
            choose("library");
        closeViewer();
        view = v;
        if (v === "all")
            Qt.callLater(scrollToEnd);
    }
    function scrollToEnd() {
        if (gridLoader.item)
            gridLoader.item.positionViewAtEnd();
    }
    function zoomBy(step) {
        if (shownRow >= 0) {
            if (step < 0) viewerItem.zoomIn(); else viewerItem.zoomOut();
            return;
        }
        if (showingGroups)
            return;
        const g = gridLoader.item;
        const keep = g ? g.firstVisible : -1;
        zoomIndex = Math.max(0, Math.min(Look.zoomColumns.length - 1, zoomIndex + step));
        if (g && keep >= 0)
            Qt.callLater(() => g.scrollToRow(keep, GridView.Beginning));
    }
    function actualSize() {
        if (shownRow >= 0)
            viewerItem.actualSize();
    }
    function openViewer(row) {
        if (row < 0 || row >= photos.count)
            return;
        photos.select(row, 0);
        shownRow = row;
        photos.currentRow = row;
        content.forceActiveFocus();
    }
    function closeViewer() {
        if (editing)
            finishEdit(false);
        if (shownRow >= 0) {
            const row = shownRow;
            shownRow = -1;
            Qt.callLater(() => { if (gridLoader.item) gridLoader.item.scrollToRow(row); });
        }
        content.forceActiveFocus();
    }
    function step(delta) {
        if (shownRow < 0 || editing)
            return;
        const next = Math.max(0, Math.min(photos.count - 1, shownRow + delta));
        if (next !== shownRow) {
            shownRow = next;
            photos.select(next, 0);
        }
    }
    function toggleInfo() {
        infoShown = !infoShown;
    }
    function toggleFavourite() {
        const t = targets();
        if (t.length > 0)
            library.setFavourite(t, !photos.allFavourite(t));
    }
    function rotateTargets(degrees) {
        const t = targets();
        if (t.length > 0)
            library.rotate(t, degrees);
    }
    function deleteTargets() {
        const t = targets();
        if (t.length === 0)
            return;
        const videos = t.filter(p => photos.get(photos.rowOf(p)).video).length;
        const noun = t.length === 1 ? (videos ? "this video" : "this photo")
                   : t.length + " " + (videos === t.length ? "videos" : videos ? "items" : "photos");
        if (collection === "deleted") {
            deleteAlert.title = "Are you sure you want to delete " + noun + "?";
            deleteAlert.message = "This action can't be undone.";
        } else {
            deleteAlert.title = "Are you sure you want to delete " + noun + "?";
            deleteAlert.message = (t.length === 1 ? "It" : "They") + " will be in Recently Deleted for 30 days.";
        }
        deleteAlert.paths = t;
        deleteAlert.open();
    }
    function removeFromAlbum() {
        if (collection.startsWith("album:"))
            library.removeFromAlbum(Number(collection.slice(6)), targets());
    }
    function newAlbum(withSelection) {
        const paths = withSelection ? targets() : [];
        const id = library.createAlbum(library.uniqueAlbumName("Untitled Album"), paths);
        if (!withSelection)
            choose("album:" + id);
        // Its name is typed straight away, once the album's row is there.
        Qt.callLater(() => sidebar.renaming = id);
    }
    function importItems(folder) {
        const n = library.importChosen(folder);
        if (n > 0)
            choose("imports");
    }
    function playSlideshow() {
        const t = photos.selectionCount > 1 ? photos.selectedPaths() : null;
        const slides = [];
        let from = 0;
        for (let i = 0; i < photos.count; ++i) {
            const info = photos.get(i);
            if (info.video || (t && t.indexOf(info.path) < 0))
                continue;
            if (shownRow === i)
                from = slides.length;
            slides.push({ source: info.edited ? String(info.thumb).replace("image://thumb/", "image://render/") : info.fileUrl });
        }
        if (slides.length > 0)
            slideshow.start(slides, from);
    }
    function startEdit() {
        if (shownRow < 0) {
            const t = targets();
            if (t.length !== 1)
                return;
            openViewer(photos.rowOf(t[0]));
        }
        if (shownRow < 0 || photos.get(shownRow).video)
            return;
        editor.begin(photos.pathAt(shownRow));
        editMode = "adjust";
        editing = true;
    }
    function finishEdit(save) {
        if (!editing)
            return;
        if (save)
            editor.done();
        else
            editor.cancel();
        editing = false;
        content.forceActiveFocus();
    }
    function cancelEdit() {
        if (editor.changedSinceStart)
            discardAlert.open();
        else
            finishEdit(false);
    }
    function focusSearch() {
        closeViewer();
        searchOpen = true;
        Qt.callLater(toolbar.focusSearch);
    }
    function openSettings() {
        settingsWindow.show();
        settingsWindow.raise();
        settingsWindow.requestActivate();
    }

    Connections {
        target: door
        function onActivateRequested() {
            window.show();
            window.raise();
            window.requestActivate();
        }
    }
    Connections {
        target: library
        function onFailed(title, message) {
            failure.title = title;
            failure.message = message;
            failure.open();
        }
    }
    // The photo open stays the same one when the list changes under it.
    Connections {
        target: photoModel
        function onModelReset() {
            if (window.shownRow >= photos.count)
                window.shownRow = photos.count - 1;
            if (window.shownRow < 0 && window.editing)
                window.finishEdit(false);
        }
    }

    Binding {
        target: Tokens
        property: "dark"
        value: forcedAppearance === "dark"
        when: forcedAppearance === "dark" || forcedAppearance === "light"
    }

    AppMenuBar {
        host: window
    }
    Shortcut {
        sequences: [StandardKey.Quit]
        onActivated: Qt.quit()
    }
    // Keys the menus show but that would get in the way of typing, kept here.
    Shortcut {
        sequence: "."
        enabled: !window.textFocus && window.collection !== "deleted" && window.targetList.length > 0 && !window.editing
        onActivated: window.toggleFavourite()
    }
    Shortcut {
        sequences: ["Delete", "Backspace", "Ctrl+Backspace"]
        enabled: !window.textFocus && window.targetList.length > 0 && !window.editing
        onActivated: window.deleteTargets()
    }

    // ---- the window's frame ----------------------------------------------------------

    WindowShadow {
        window: window
        shown: window.visibility !== Window.Maximized && window.visibility !== Window.FullScreen
        radius: Tokens.windowRadius
        blur: Tokens.windowShadow[0].blur
        offset: Tokens.windowShadow[0].y
        strength: window.shadowColor.a
        edge: window.hairlineColor.a
    }
    readonly property color shadowColor: Tokens.windowShadow[0].color
    readonly property color hairlineColor: (Tokens.dark ? Tokens.shadowsDarkSecondary : Tokens.windowShadow)[1].color

    Item {
        id: frame
        anchors.fill: parent

        WindowFrame {
            id: windowFrame
            anchors.fill: parent

            WindowBackground {
                anchors.fill: parent
                sidebar: window.sidebarShown && !window.editing ? sidebar : null
            }

            // ---- the content: the grid, Years and Months, a photo, Edit ----------------
            FocusScope {
                id: content
                x: window.editing ? 0 : window.contentX
                width: parent.width - x
                height: parent.height
                focus: true

                Keys.onPressed: (event) => {
                    const mods = event.modifiers;
                    if (window.editing) {
                        if (event.key === Qt.Key_Escape) window.cancelEdit();
                        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) window.finishEdit(true);
                        else if (event.key === Qt.Key_M && !event.isAutoRepeat) editView.showOriginal = true;
                        else return;
                    } else if (window.shownRow >= 0) {
                        if (event.key === Qt.Key_Escape || (event.key === Qt.Key_Space && !viewerItem.isVideo)) window.closeViewer();
                        else if (event.key === Qt.Key_Left) window.step(-1);
                        else if (event.key === Qt.Key_Right) window.step(1);
                        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) window.startEdit();
                        else return;
                    } else if (!window.showingGroups) {
                        const g = gridLoader.item;
                        let row = photos.currentRow;
                        const n = photos.count;
                        if (n === 0)
                            return;
                        let next = -1;
                        if (event.key === Qt.Key_Left) next = row < 0 ? n - 1 : row - 1;
                        else if (event.key === Qt.Key_Right) next = row < 0 ? n - 1 : row + 1;
                        else if (event.key === Qt.Key_Up) next = row < 0 ? n - 1 : row - window.columns;
                        else if (event.key === Qt.Key_Down) next = row < 0 ? n - 1 : row + window.columns;
                        else if (event.key === Qt.Key_Home) next = 0;
                        else if (event.key === Qt.Key_End) next = n - 1;
                        else if ((event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && row >= 0) {
                            if (event.key === Qt.Key_Space || window.collection === "deleted") window.openViewer(row);
                            else { window.openViewer(row); window.startEdit(); }
                            event.accepted = true;
                            return;
                        } else if (event.key === Qt.Key_Escape) {
                            photos.clearSelection();
                            if (window.searchOpen) { window.searchOpen = false; photos.search = ""; }
                        } else return;
                        if (next >= 0) {
                            next = Math.max(0, Math.min(n - 1, next));
                            photos.select(next, mods & Qt.ShiftModifier);
                            if (g) g.scrollToRow(next);
                        }
                    } else if (event.key === Qt.Key_Escape && window.view === "months") {
                        window.view = "years";
                    } else return;
                    event.accepted = true;
                }
                Keys.onReleased: (event) => {
                    if (event.key === Qt.Key_M && !event.isAutoRepeat)
                        editView.showOriginal = false;
                }

                Item {
                    id: scrolled
                    anchors.fill: parent
                    visible: window.shownRow < 0 && !window.editing

                    Loader {
                        id: gridLoader
                        anchors.fill: parent
                        active: !window.showingGroups
                        sourceComponent: PhotoGrid {
                            photos: photoModel
                            columns: window.squareGrid ? Math.max(window.columns, Look.squareFrom) : window.columns
                            onOpened: (row) => window.openViewer(row)
                            onMenuRequested: (row) => gridMenu.popup()
                            onZoomRequested: (step) => window.zoomBy(step)
                            Component.onCompleted: Qt.callLater(positionViewAtEnd)
                        }
                    }
                    Loader {
                        id: groupsLoader
                        anchors.fill: parent
                        active: window.showingGroups
                        sourceComponent: GroupsView {
                            photos: photoModel
                            level: window.view
                            onPicked: (group) => {
                                if (window.view === "years") {
                                    window.view = "months";
                                    Qt.callLater(() => groupsLoader.item.scrollToYear(group.year));
                                } else {
                                    window.view = "all";
                                    Qt.callLater(() => gridLoader.item.scrollToRow(group.row, GridView.Beginning));
                                }
                            }
                        }
                    }

                    // Nothing to show: what this collection is, as Photos says it.
                    Column {
                        anchors.centerIn: parent
                        visible: photos.count === 0
                        spacing: 6
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: library.scanning && library.count === 0 ? "Looking for Photos…"
                                : photos.search !== "" ? "No Results"
                                : window.collection === "deleted" ? "No Recently Deleted Items"
                                : window.collection === "favourites" ? "No Favorites"
                                : window.collection.startsWith("album:") ? "No Photos or Videos"
                                : "No Photos or Videos"
                            color: Tokens.colors.labelsSecondary
                            font.pixelSize: 20
                            font.weight: Font.Bold
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: Math.min(implicitWidth, 380)
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.WordWrap
                            text: photos.search !== "" ? "Try a new search."
                                : window.collection === "deleted" ? "Photos and videos you delete stay here for 30 days."
                                : window.collection === "favourites" ? "Click the heart on a photo or video to add it here."
                                : window.collection.startsWith("album:") ? "Drag photos and videos onto the album in the sidebar."
                                : window.collection === "library" && !library.scanning ? "Pictures and videos in your Pictures folder show here. Choose File > Import to bring in more."
                                : ""
                            color: Tokens.colors.labelsTertiary
                            font.pixelSize: WindowMetrics.body
                        }
                    }
                }

                // WaveOS's scroll edge: what scrolls under the toolbar is blurred and fades
                // into the window.
                Item {
                    id: edge
                    width: parent.width
                    height: Look.edgeDepth
                    visible: scrolled.visible && photos.count > 0

                    ShaderEffectSource {
                        id: edgeSource
                        anchors.fill: parent
                        sourceItem: scrolled
                        sourceRect: Qt.rect(0, 0, width, height)
                        visible: false
                        live: true
                    }
                    Rectangle {
                        id: edgeMask
                        anchors.fill: parent
                        visible: false
                        layer.enabled: true
                        gradient: Gradient {
                            GradientStop { position: 0; color: "white" }
                            GradientStop { position: 0.55; color: Qt.rgba(1, 1, 1, 0.8) }
                            GradientStop { position: 1; color: "transparent" }
                        }
                    }
                    MultiEffect {
                        anchors.fill: parent
                        source: edgeSource
                        blurEnabled: true
                        blur: 1
                        blurMax: 32
                        maskEnabled: true
                        maskSource: edgeMask
                    }
                    Rectangle {
                        anchors.fill: parent
                        readonly property color bg: Tokens.colors.windowBackground
                        gradient: Gradient {
                            GradientStop { position: 0; color: Qt.rgba(edge.bgColor.r, edge.bgColor.g, edge.bgColor.b, 0.55) }
                            GradientStop { position: 1; color: Qt.rgba(edge.bgColor.r, edge.bgColor.g, edge.bgColor.b, 0) }
                        }
                    }
                    readonly property color bgColor: Tokens.colors.windowBackground
                }

                Viewer {
                    id: viewerItem
                    anchors.fill: parent
                    visible: window.shownRow >= 0 && !window.editing
                    photos: photoModel
                    row: window.shownRow
                    rightInset: window.infoShown ? Look.infoWidth + 16 : 0
                    onStep: (delta) => window.step(delta)
                }

                EditView {
                    id: editView
                    anchors.fill: parent
                    visible: window.editing
                    mode: window.editMode
                    originalInfo: window.editing && window.shownRow >= 0 ? photos.get(window.shownRow) : ({})
                }

                // Info: beside the photo open, or over the grid for the one selected.
                InfoPanel {
                    id: infoPanel
                    visible: window.infoShown && !window.editing && info.path !== undefined
                    x: parent.width - width - 10
                    y: Look.toolbarHeight + 4
                    height: Math.min(implicitHeight, parent.height - y - 10)
                    info: {
                        library.revision;
                        photos.selectionCount;
                        const row = window.shownRow >= 0 ? window.shownRow
                                  : window.targetList.length === 1 ? photos.rowOf(window.targetList[0]) : -1;
                        return row >= 0 ? photos.get(row) : ({});
                    }
                    onFavouriteToggled: library.setFavourite([info.path], !info.favourite)
                    onCaptionEdited: (text) => library.setCaption(info.path, text)
                }

                // The room above the content moves the window.
                WindowMover {
                    width: parent.width
                    height: Look.toolbarHeight
                }

                PhotoToolbar {
                    id: toolbar
                    host: window
                    viewer: viewerItem
                    grid: gridLoader.item
                    onReturnFocus: content.forceActiveFocus()
                }
            }

            Sidebar {
                id: sidebar
                visible: window.sidebarShown && !window.editing
                width: Look.sidebarWidth
                height: parent.height
                current: window.collection
                albums: library.albums
                onChosen: (key) => window.choose(key)
                onNewAlbum: window.newAlbum(false)
                onDropped: (key, paths) => library.addToAlbum(Number(key.slice(6)), paths)
                onRenameAlbum: (id, name) => library.renameAlbum(id, name)
                onDeleteAlbum: (id) => {
                    if (window.collection === "album:" + id)
                        window.choose("library");
                    library.deleteAlbum(id);
                }
            }
            // The sidebar's own button, vertically centered on the traffic lights' row:
            // the design system's macOS sidebar toggle on the sidebar's glass.
            SidebarToggle {
                visible: sidebar.visible
                x: Look.sidebarWidth - 14 - width
                y: sidebar.look.margin + sidebar.look.padding[0] + 7 - height / 2
                style: GlassButton.Flat
                shown: true
                shortcutText: "⌃⌥S"
                onToggleRequested: window.sidebarShown = false
            }
        }
    }

    // ---- menus and alerts --------------------------------------------------------------

    Menu {
        id: gridMenu
        popupType: T.Popup.Window
        readonly property bool deleted: window.collection === "deleted"
        MenuItem { text: "Get Info"; visible: !gridMenu.deleted; onTriggered: window.infoShown = true }
        MenuItem { text: "Rotate Clockwise"; visible: !gridMenu.deleted; enabled: !window.targetIsVideo(); onTriggered: window.rotateTargets(90) }
        MenuItem {
            text: photos.allFavourite(window.targetList) ? "Unfavorite" : "Favorite"
            visible: !gridMenu.deleted
            onTriggered: window.toggleFavourite()
        }
        MenuItem { text: "Edit"; visible: !gridMenu.deleted; enabled: window.targetList.length === 1 && !window.targetIsVideo(); onTriggered: window.startEdit() }
        MenuItem { text: "Revert to Original"; visible: !gridMenu.deleted; onTriggered: library.revert(window.targets()) }
        MenuSeparator { visible: !gridMenu.deleted }
        MenuItem { text: "Copy"; visible: !gridMenu.deleted; onTriggered: library.copyToClipboard(window.targets()) }
        MenuItem { text: "Duplicate"; visible: !gridMenu.deleted; onTriggered: library.duplicate(window.targets()) }
        MenuItem { text: "New Album with Selection"; visible: !gridMenu.deleted; onTriggered: window.newAlbum(true) }
        MenuItem {
            text: "Remove from Album"
            visible: window.collection.startsWith("album:")
            onTriggered: window.removeFromAlbum()
        }
        MenuItem { text: "Show in Files"; visible: !gridMenu.deleted; enabled: window.targetList.length === 1; onTriggered: library.showInFiles(window.targets()[0]) }
        MenuSeparator {}
        MenuItem { text: "Recover"; visible: gridMenu.deleted; onTriggered: library.recover(window.targets()) }
        MenuItem { text: "Delete"; onTriggered: window.deleteTargets() }
    }

    Alert {
        id: deleteAlert
        parent: windowFrame.surfaceItem
        property var paths: []
        buttons: ["Cancel", "Delete"]
        defaultButton: 1
        destructiveButton: 1
        onButtonClicked: (index) => {
            if (index !== 1)
                return;
            if (window.collection === "deleted")
                library.purge(paths);
            else {
                const wasShown = window.shownRow;
                library.remove(paths);
                if (wasShown >= 0)
                    window.shownRow = Math.min(wasShown, photos.count - 1);
            }
        }
    }
    Alert {
        id: discardAlert
        parent: windowFrame.surfaceItem
        title: "Do you want to keep the changes you made?"
        message: "Your changes will be lost if you don't keep them."
        buttons: ["Keep Changes", "Discard", "Cancel"]
        defaultButton: 0
        onButtonClicked: (index) => {
            if (index === 0) window.finishEdit(true);
            else if (index === 1) window.finishEdit(false);
        }
    }
    Alert {
        id: failure
        parent: windowFrame.surfaceItem
        buttons: ["OK"]
    }

    Slideshow {
        id: slideshow
        onEnded: window.requestActivate()
    }
    SettingsWindow {
        id: settingsWindow
    }

    // Every edge and corner resizes the window.
    ResizeEdges { anchors.fill: parent; thickness: Look.resizeEdge }
}
