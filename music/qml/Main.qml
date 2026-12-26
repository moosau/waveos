pragma ComponentBehavior: Bound
import QtCore
import QtQuick
import QtQuick.Effects
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSMusic

// Music's window: the design system's sidebar
// at the left, the page chosen filling the rest with no toolbar of its own (Back, and the
// search field at the top right, float on glass over it), and the player, a capsule of
// glass, floating over the foot of the page. Up Next and Lyrics open in a panel at the
// right. The window draws its own frame.
Window {
    id: window

    width: Look.windowWidth
    height: Look.windowHeight
    minimumWidth: Look.windowMinimumWidth
    minimumHeight: Look.windowMinimumHeight
    visible: true
    title: "Music"
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"

    // The app's library (a context property), under a name the models' own does not hide.
    readonly property Library theLibrary: library

    // ---- where the window is ---------------------------------------------------------

    // What has been opened, in order: a page of the sidebar first, then an album or an
    // artist opened from it, which Back goes back from. Each is {kind, ...}.
    ListModel {
        id: trail
    }
    readonly property var here: trail.count > 0 ? JSON.parse(trail.get(trail.count - 1).entry) : ({ kind: "" })
    readonly property var root: trail.count > 0 ? JSON.parse(trail.get(0).entry) : ({ kind: "" })
    property Item page: null
    // "upNext", "lyrics" or "".
    property string panel: ""
    property string searchText: ""

    readonly property bool textFocus: activeFocusItem !== null && activeFocusItem.hasOwnProperty("cursorPosition")
    readonly property var chosenPaths: page && page.selection !== undefined ? page.selection : []

    function showPage(id) {
        trail.clear();
        trail.append({ entry: JSON.stringify({ kind: id }) });
        remembered.page = id;
    }
    function push(entry) {
        trail.append({ entry: JSON.stringify(entry) });
    }
    function goBack() {
        if (trail.count > 1)
            trail.remove(trail.count - 1);
    }
    function openAlbum(key) {
        push({ kind: "album", key: key });
    }
    function openArtist(name) {
        push({ kind: "artist", name: name });
    }
    function playAlbum(key, shuffled) {
        const songs = library.album(key).songs || [];
        player.playSongs(songs.map(s => s.path), shuffled ? -1 : 0, shuffled);
    }
    function playPause() {
        if (player.hasCurrent)
            player.playPause();
        else if (chosenPaths.length > 0)
            player.playSongs(chosenPaths, 0, false);
        else {
            // Nothing chosen: the library's songs, from the first.
            const all = library.albums();
            if (all.length > 0)
                playAlbum(all[0].key, false);
        }
    }
    function goToCurrent() {
        if (player.hasCurrent)
            openAlbum(player.current.albumKey);
    }
    function togglePanel(which) {
        panel = panel === which ? "" : which;
    }
    function focusSearch() {
        searchField.forceActiveFocus();
        searchField.selectAll();
    }
    function selectAll() {
        if (page && page.selectAll)
            page.selectAll();
    }
    function newPlaylist(paths) {
        const id = library.createPlaylist(library.uniquePlaylistName("Untitled Playlist"), paths || []);
        showPage("playlist:" + id);
        sidebar.renaming = id;
    }
    function moveInPlaylist(positions, to) {
        if (root.kind.startsWith("playlist:"))
            library.movePlaylistItems(Number(root.kind.slice(9)), positions, to);
    }
    function removeFromPlaylist() {
        if (root.kind.startsWith("playlist:") && page && page.selectedPositions)
            library.removeFromPlaylist(Number(root.kind.slice(9)), page.selectedPositions());
    }
    // The menu of songs: inPlaylist 1 when they are a playlist's rows.
    function songMenu(paths, inPlaylist) {
        songMenuItems.paths = paths;
        songMenuItems.inPlaylist = inPlaylist === 1;
        songMenuItems.popup();
    }
    function albumMenu(key) {
        albumMenuItems.key = key;
        albumMenuItems.popup();
    }
    function playlistMenu(id) {
        playlistMenuItems.playlistId = id;
        playlistMenuItems.popup();
    }
    function songInfo(path) {
        const s = library.song(path);
        if (!s.path)
            return;
        info.title = s.title;
        info.message = [s.artist + (s.album ? " — " + s.album : ""),
                        (s.genre ? s.genre + "   " : "") + (s.year > 0 ? s.year : ""),
                        s.durationText + "   " + (s.kind || "") + (s.bitrate > 0 ? "   " + s.bitrate + " kbit/s" : "")
                            + (s.sampleRate > 0 ? "   " + (s.sampleRate / 1000).toFixed(1) + " kHz" : ""),
                        "Plays: " + s.plays,
                        s.path].filter(l => l.trim() !== "").join("\n");
        info.open();
    }
    function openSettings() {
        settingsWindow.show();
        settingsWindow.raise();
        settingsWindow.requestActivate();
    }
    function sourceOf(kind) {
        if (kind.startsWith("playlist:"))
            return playlistPage;
        switch (kind) {
        case "search": return searchPage;
        case "recent": return recentPage;
        case "albums": return albumsPage;
        case "songs": return songsPage;
        case "artists": case "artist": return artistsPage;
        case "genres": return genresPage;
        case "playlists": return playlistsPage;
        case "album": return albumPage;
        }
        return albumsPage;
    }

    // The page last shown is shown again next time.
    Settings {
        id: remembered
        category: "window"
        property string page: "albums"
    }
    Component.onCompleted: showPage(startPage !== "" ? startPage : remembered.page.startsWith("playlist:") ? "playlists" : remembered.page)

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
            info.title = title;
            info.message = message;
            info.open();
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
    // Space plays and pauses, unless something is being typed.
    Shortcut {
        sequence: "Space"
        enabled: !window.textFocus
        onActivated: window.playPause()
    }
    Shortcut {
        sequences: ["Delete", "Backspace"]
        enabled: !window.textFocus && window.root.kind.startsWith("playlist:") && window.chosenPaths.length > 0
        onActivated: window.removeFromPlaylist()
    }
    Shortcut {
        sequence: "Ctrl+["
        enabled: trail.count > 1
        onActivated: window.goBack()
    }

    // ---- the window's frame ----------------------------------------------------------

    readonly property color shadowColor: Tokens.windowShadow[0].color
    readonly property color hairlineColor: (Tokens.dark ? Tokens.shadowsDarkSecondary : Tokens.windowShadow)[1].color
    WindowShadow {
        window: window
        shown: window.visibility !== Window.Maximized && window.visibility !== Window.FullScreen
        radius: Tokens.windowRadius
        blur: Tokens.windowShadow[0].blur
        offset: Tokens.windowShadow[0].y
        strength: window.shadowColor.a
        edge: window.hairlineColor.a
    }

    Item {
        id: frame
        anchors.fill: parent

        readonly property real radius: window.visibility === Window.Maximized || window.visibility === Window.FullScreen ? 0 : Tokens.windowRadius

        Rectangle {
            id: shape
            anchors.fill: parent
            radius: frame.radius
            visible: false
            layer.enabled: true
        }

        Item {
            id: rounded
            anchors.fill: parent
            layer.enabled: frame.radius > 0
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: shape
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1
            }

            WindowBackground {
                anchors.fill: parent
                sidebar: sidebar
            }

            Item {
                id: content
                x: Look.sidebarWidth
                width: parent.width - x - (window.panel !== "" ? Look.panelWidth + 8 : 0)
                height: parent.height

                // The pages: the one on top shows; those under it wait for Back.
                Repeater {
                    model: trail
                    Loader {
                        id: loader
                        required property string entry
                        required property int index
                        readonly property var args: JSON.parse(entry)
                        anchors.fill: parent
                        visible: index === trail.count - 1
                        sourceComponent: window.sourceOf(args.kind)
                        onLoaded: if (visible) window.page = item
                        onVisibleChanged: if (visible) window.page = item
                        property var pageArgs: args
                    }
                }

                // The top of the page fades into the window, under Back and Search.
                Rectangle {
                    id: edge
                    width: parent.width
                    height: 50
                    readonly property color bg: Tokens.colors.windowBackground
                    visible: window.page !== null && window.page.contentY !== undefined && window.page.contentY + (window.page.topMargin || 0) > 2
                    gradient: Gradient {
                        GradientStop { position: 0; color: edge.bg }
                        GradientStop { position: 0.6; color: Qt.rgba(edge.bg.r, edge.bg.g, edge.bg.b, 0.9) }
                        GradientStop { position: 1; color: Qt.rgba(edge.bg.r, edge.bg.g, edge.bg.b, 0) }
                    }
                }
                WindowMover {
                    width: parent.width
                    height: 48
                }

                GlassButton {
                    implicitHeight: Look.glassSize
                    glyphSize: 16
                    visible: trail.count > 1
                    x: Look.backX
                    y: Look.barCentre - height / 2
                    glyph: "chevronLeft"
                    onClicked: window.goBack()
                }

                // An album's More, before Search: the same menu as a right click on the album.
                GlassButton {
                    implicitHeight: Look.glassSize
                    symbolSize: 21
                    visible: window.here.kind === "album"
                    anchors.right: searchField.left
                    anchors.rightMargin: Look.barGap
                    y: Look.barCentre - height / 2
                    symbol: Look.sym("music-more")
                    onClicked: window.albumMenu(window.here.key)
                }

                // Search, at the top right of every page: what is typed shows on Search.
                SearchField {
                    id: searchField
                    anchors.right: parent.right
                    anchors.rightMargin: Look.barEnd
                    y: Look.barCentre - height / 2
                    width: Look.searchWidth
                    toolbar: true
                    controlSize: Design.Large
                    placeholderText: "Search"
                    onTextChanged: {
                        window.searchText = text;
                        if (text !== "" && window.root.kind !== "search")
                            window.showPage("search");
                    }
                    onCleared: window.searchText = ""
                    // As macOS: Escape empties the field first, then leaves it.
                    Keys.onEscapePressed: {
                        if (text.length > 0)
                            clear();
                        else
                            focus = false;
                    }
                }

                PlayerBar {
                    id: playerBar
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.horizontalCenterOffset: window.panel === "" ? Look.playerShift : 0
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: Look.playerBottom
                    // 70 in from each side, as Music has it, but never so narrow that the song has no room.
                    width: Math.min(Look.playerMaxWidth, parent.width - 24, Math.max(560, parent.width - 2 * Look.playerInset))
                    lyricsOpen: window.panel === "lyrics"
                    upNextOpen: window.panel === "upNext"
                    onLyricsToggled: window.togglePanel("lyrics")
                    onUpNextToggled: window.togglePanel("upNext")
                    onSongClicked: player.hasCurrent ? window.goToCurrent() : window.playPause()
                }

                // Nothing in the library yet. The pages of playlists have things of their own to
                // show without any songs.
                Column {
                    anchors.centerIn: parent
                    visible: library.count === 0 && !window.root.kind.startsWith("playlist")
                    spacing: 6
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: library.scanning ? "Looking for Music…" : "No Music"
                        color: Tokens.colors.labelsSecondary
                        font.pixelSize: 20
                        font.weight: Font.Bold
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: !library.scanning
                        text: "Songs in your Music folder show here. Choose File > Add to Library to add more."
                        color: Tokens.colors.labelsTertiary
                        font.pixelSize: 13
                    }
                }
            }

            SidePanel {
                visible: window.panel !== ""
                mode: window.panel
                x: parent.width - width - 8
                y: 8
                width: Look.panelWidth
                height: parent.height - 16
            }

            Sidebar {
                id: sidebar
                width: Look.sidebarWidth
                height: parent.height
                current: window.root.kind
                onChosen: (page) => {
                    if (page === "search") {
                        window.showPage("search");
                        window.focusSearch();
                    } else
                        window.showPage(page);
                }
                onNewPlaylist: window.newPlaylist([])
                onDropped: (id, paths) => {
                    if (id < 0)
                        window.newPlaylist(paths);
                    else
                        library.addToPlaylist(id, paths);
                }
                onPlaylistMenu: (id) => window.playlistMenu(id)
            }
        }

        // The line just inside a dark window (none in Light).
        Rectangle {
            anchors.fill: parent
            radius: frame.radius
            color: "transparent"
            border.width: 1
            border.color: Tokens.colors.windowRim
        }
    }

    // ---- the pages ---------------------------------------------------------------------

    Component {
        id: searchPage
        SearchPage {
            host: window
            text: window.searchText
        }
    }
    Component {
        id: recentPage
        AlbumGrid {
            heading: "Recently Added"
            albums: {
                library.revision;
                return library.albums("", "", "added");
            }
            onOpened: (key) => window.openAlbum(key)
            onPlayRequested: (key, shuffled) => window.playAlbum(key, shuffled)
            onMenuRequested: (key) => window.albumMenu(key)
        }
    }
    Component {
        id: albumsPage
        AlbumGrid {
            heading: "Albums"
            albums: {
                library.revision;
                return library.albums();
            }
            onOpened: (key) => window.openAlbum(key)
            onPlayRequested: (key, shuffled) => window.playAlbum(key, shuffled)
            onMenuRequested: (key) => window.albumMenu(key)
        }
    }
    Component {
        id: songsPage
        SongTable {
            host: window
            heading: "Songs"
            songs: SongModel {
                library: window.theLibrary
                source: "all"
            }
        }
    }
    Component {
        id: artistsPage
        SplitPage {
            host: window
            kind: "artists"
            // An artist opened from elsewhere is the one chosen.
            chosen: parent && parent.pageArgs && parent.pageArgs.name ? parent.pageArgs.name : ""
        }
    }
    Component {
        id: genresPage
        SplitPage {
            host: window
            kind: "genres"
        }
    }
    Component {
        id: playlistsPage
        PlaylistsPage {
            host: window
        }
    }
    Component {
        id: playlistPage
        PlaylistPage {
            host: window
            playlistId: Number((parent && parent.pageArgs ? parent.pageArgs.kind : "playlist:-1").slice(9))
        }
    }
    Component {
        id: albumPage
        AlbumPage {
            host: window
            albumKey: parent && parent.pageArgs ? parent.pageArgs.key : ""
        }
    }

    // ---- menus and alerts --------------------------------------------------------------

    Menu {
        id: songMenuItems
        popupType: T.Popup.Window
        property var paths: []
        property bool inPlaylist: false
        readonly property var first: paths.length > 0 ? library.song(paths[0]) : ({})
        MenuItem { text: "Play Next"; onTriggered: player.playNext(songMenuItems.paths) }
        MenuItem { text: "Play Later"; onTriggered: player.playLater(songMenuItems.paths) }
        MenuSeparator {}
        Menu {
            id: addToMenu
            title: "Add to Playlist"
            MenuItem { text: "New Playlist"; onTriggered: window.newPlaylist(songMenuItems.paths) }
            MenuSeparator {}
            Instantiator {
                model: library.playlists
                delegate: MenuItem {
                    required property var modelData
                    text: modelData.name
                    onTriggered: library.addToPlaylist(modelData.id, songMenuItems.paths)
                }
                onObjectAdded: (index, object) => addToMenu.insertItem(index + 2, object)
                onObjectRemoved: (index, object) => addToMenu.removeItem(object)
            }
        }
        MenuItem {
            text: "Remove from Playlist"
            visible: songMenuItems.inPlaylist
            height: visible ? implicitHeight : 0
            onTriggered: window.removeFromPlaylist()
        }
        MenuSeparator {}
        MenuItem {
            text: songMenuItems.first.favourite ? "Unfavorite" : "Favorite"
            onTriggered: library.setFavourite(songMenuItems.paths, !songMenuItems.first.favourite)
        }
        MenuSeparator {}
        MenuItem { text: "Go to Album"; enabled: songMenuItems.paths.length === 1; onTriggered: window.openAlbum(songMenuItems.first.albumKey) }
        MenuItem { text: "Go to Artist"; enabled: songMenuItems.paths.length === 1; onTriggered: window.openArtist(songMenuItems.first.albumArtist) }
        MenuItem { text: "Get Info"; enabled: songMenuItems.paths.length === 1; onTriggered: window.songInfo(songMenuItems.paths[0]) }
        MenuItem { text: "Show in Files"; enabled: songMenuItems.paths.length === 1; onTriggered: library.showInFiles(songMenuItems.paths[0]) }
    }
    Menu {
        id: albumMenuItems
        popupType: T.Popup.Window
        property string key
        function paths() {
            return (library.album(key).songs || []).map(s => s.path);
        }
        MenuItem { text: "Play"; onTriggered: window.playAlbum(albumMenuItems.key, false) }
        MenuItem { text: "Shuffle"; onTriggered: window.playAlbum(albumMenuItems.key, true) }
        MenuItem { text: "Play Next"; onTriggered: player.playNext(albumMenuItems.paths()) }
        MenuItem { text: "Play Later"; onTriggered: player.playLater(albumMenuItems.paths()) }
        MenuSeparator {}
        Menu {
            id: albumAddTo
            title: "Add to Playlist"
            MenuItem { text: "New Playlist"; onTriggered: window.newPlaylist(albumMenuItems.paths()) }
            MenuSeparator {}
            Instantiator {
                model: library.playlists
                delegate: MenuItem {
                    required property var modelData
                    text: modelData.name
                    onTriggered: library.addToPlaylist(modelData.id, albumMenuItems.paths())
                }
                onObjectAdded: (index, object) => albumAddTo.insertItem(index + 2, object)
                onObjectRemoved: (index, object) => albumAddTo.removeItem(object)
            }
        }
        MenuSeparator {}
        MenuItem { text: "Go to Artist"; onTriggered: window.openArtist(library.album(albumMenuItems.key).artist) }
        MenuItem {
            text: "Show in Files"
            onTriggered: {
                const p = albumMenuItems.paths();
                if (p.length > 0)
                    library.showInFiles(p[0]);
            }
        }
    }
    Menu {
        id: playlistMenuItems
        popupType: T.Popup.Window
        property int playlistId: -1
        MenuItem { text: "Play"; onTriggered: player.playSongs(window.playlistSongs(playlistMenuItems.playlistId), 0, false) }
        MenuItem { text: "Shuffle"; onTriggered: player.playSongs(window.playlistSongs(playlistMenuItems.playlistId), -1, true) }
        MenuSeparator {}
        MenuItem { text: "Rename"; onTriggered: sidebar.renaming = playlistMenuItems.playlistId }
        MenuItem {
            text: "Delete Playlist"
            onTriggered: {
                deleteAlert.playlistId = playlistMenuItems.playlistId;
                deleteAlert.title = "Are you sure you want to delete the playlist “" + library.playlistName(playlistMenuItems.playlistId) + "”?";
                deleteAlert.open();
            }
        }
    }
    function playlistSongs(id) {
        return playlistModel.forPlaylist(id);
    }
    SongModel {
        id: playlistModel
        library: window.theLibrary
        source: "playlist:-1"
        function forPlaylist(id) {
            source = "playlist:" + id;
            return paths();
        }
    }

    Alert {
        id: deleteAlert
        parent: rounded
        property int playlistId: -1
        message: "The songs stay in your library."
        buttons: ["Cancel", "Delete"]
        defaultButton: 1
        destructiveButton: 1
        onButtonClicked: (index) => {
            if (index !== 1)
                return;
            if (window.root.kind === "playlist:" + playlistId)
                window.showPage("playlists");
            library.deletePlaylist(playlistId);
        }
    }
    Alert {
        id: info
        parent: rounded
        buttons: ["OK"]
    }

    SettingsWindow {
        id: settingsWindow
    }

    // Every edge and corner resizes the window.
    ResizeEdges { anchors.fill: parent; thickness: Look.resizeEdge }
}
