pragma ComponentBehavior: Bound
import QtCore
import QtQuick
import QtQuick.Dialogs
import QtQuick.Effects
import WaveOS.Design
import WaveOSFontBook

// Font Book's window: the sidebar (the kit's glass) with Fonts (All Fonts,
// My Fonts), the system's language, the collections and the smart collections; the
// toolbar with the section's name and how many typefaces it has, the three views (a grid of
// families, their samples, or the list of families and typefaces with the preview beside
// it), the size slider, Info and the search field. Started with font files (a double click
// in Files), it opens a preview window for each instead (InstallWindow), with Install.
Window {
    id: window

    // ---- settings ---------------------------------------------------------------------------
    Settings {
        id: prefs
        // grid, samples or list.
        property string view: "grid"
        // all, mine, language, collection:<name> or smart:mono.
        property string section: "all"
        // The slider: 0 to 1.
        property real size: 0.25
        property bool sidebarShown: true
        // The collections: [{name, families: [...]}], as JSON; "" until first made.
        property string collections: ""
        property string customText: "Type here to see it in every typeface."
        property int windowWidth: Look.windowWidth
        property int windowHeight: Look.windowHeight
    }

    readonly property var collections: {
        try {
            return JSON.parse(prefs.collections);
        } catch (e) {
            return [];
        }
    }
    // Font Book's first collections, made of what this computer has: the sans-serifs of
    // today, the serifs of books, and the fonts every web browser has.
    function makeFirstCollections() {
        if (prefs.collections !== "")
            return;
        const have = FontLibrary.families.map(f => f.family);
        const pick = names => names.filter(n => have.indexOf(n) >= 0);
        prefs.collections = JSON.stringify([
            { name: "Modern", families: pick(["Inter", "Inter Display", "Ubuntu", "Noto Sans", "Cantarell", "Oxygen", "Fira Sans", "Source Sans 3", "Open Sans"]) },
            { name: "Traditional", families: pick(["Liberation Serif", "DejaVu Serif", "Noto Serif", "Gentium", "Gelasio", "Tinos", "C059", "P052"]) },
            { name: "Web", families: pick(["Liberation Sans", "Liberation Serif", "Liberation Mono", "DejaVu Sans", "DejaVu Serif", "DejaVu Sans Mono", "Noto Sans", "Noto Serif", "Noto Sans Mono", "Ubuntu"]) }
        ]);
    }

    // ---- what is shown ------------------------------------------------------------------------
    property string searchText: ""
    property string selectedFamily: ""
    property int selectedStyle: 0
    // The preview's mode: sample, repertoire, custom or info.
    property string previewMode: "sample"

    readonly property string currentSection: prefs.section
    readonly property string currentView: prefs.view
    readonly property real sliderValue: prefs.size
    readonly property bool sidebarShown: prefs.sidebarShown
    readonly property string customText: prefs.customText
    function setCustomText(text) { prefs.customText = text; }
    function setSize(value) { prefs.size = Math.max(0, Math.min(1, value)); }
    readonly property string sectionTitle: {
        const s = prefs.section;
        if (s === "all") return "All Fonts";
        if (s === "mine") return "My Fonts";
        if (s === "language") return FontLibrary.languageName;
        if (s === "smart:mono") return "Fixed Width";
        if (s.indexOf("collection:") === 0) return s.slice(11);
        return "All Fonts";
    }
    readonly property var sectionFamilies: {
        const all = FontLibrary.families;
        const s = prefs.section;
        if (s === "mine") return all.filter(f => f.anyUser);
        if (s === "language") return all.filter(f => f.inLanguage);
        if (s === "smart:mono") return all.filter(f => f.mono);
        if (s.indexOf("collection:") === 0) {
            const c = collections.find(c => c.name === s.slice(11));
            return c ? all.filter(f => c.families.indexOf(f.family) >= 0) : [];
        }
        return all;
    }
    readonly property var shownFamilies: {
        const text = searchText.trim().toLowerCase();
        if (text === "")
            return sectionFamilies;
        return sectionFamilies.filter(f => f.family.toLowerCase().indexOf(text) >= 0
                                         || f.styles.some(s => s.fullName.toLowerCase().indexOf(text) >= 0));
    }
    readonly property int shownTypefaces: shownFamilies.reduce((n, f) => n + f.count, 0)
    readonly property var familyEntry: FontLibrary.families.find(f => f.family === selectedFamily) || null
    readonly property var styleEntry: familyEntry ? familyEntry.styles[Math.min(selectedStyle, familyEntry.styles.length - 1)] : null

    // The slider's sizes: a tile from 80 to 220; a sample from 12 to 96 points.
    readonly property real tileSize: 80 + prefs.size * 140
    readonly property real sampleSize: Math.round(12 + prefs.size * 84)

    function select(family, style) {
        selectedFamily = family;
        selectedStyle = style === undefined ? 0 : style;
    }
    // A family opened (a double click on its tile or sample): the list, with it chosen.
    function openFamily(family) {
        // A family the section shown does not have (one just installed): All Fonts.
        if (!sectionFamilies.some(f => f.family === family)) {
            prefs.section = "all";
            toolbar.clearSearch();
        }
        select(family, 0);
        prefs.view = "list";
    }
    function setView(view) {
        prefs.view = view;
    }
    function setSection(section) {
        prefs.section = section;
    }
    function toggleSidebar() {
        prefs.sidebarShown = !prefs.sidebarShown;
    }
    function grow(by) {
        prefs.size = Math.max(0, Math.min(1, prefs.size + by));
    }
    function focusSearch() {
        toolbar.focusSearch();
    }

    // ---- collections ------------------------------------------------------------------------
    function saveCollections(list) {
        prefs.collections = JSON.stringify(list);
    }
    function newCollection(families) {
        const list = collections.slice();
        let name = "New Collection";
        for (let n = 2; list.some(c => c.name === name); n++)
            name = "New Collection " + n;
        list.push({ name: name, families: families || [] });
        saveCollections(list);
        prefs.section = "collection:" + name;
        sidebar.rename(name);
    }
    function renameCollection(from, to) {
        to = to.trim();
        if (to === "" || to === from || collections.some(c => c.name === to))
            return;
        saveCollections(collections.map(c => c.name === from ? { name: to, families: c.families } : c));
        if (prefs.section === "collection:" + from)
            prefs.section = "collection:" + to;
    }
    function deleteCollection(name) {
        saveCollections(collections.filter(c => c.name !== name));
        if (prefs.section === "collection:" + name)
            prefs.section = "all";
    }
    function addToCollection(name, family) {
        saveCollections(collections.map(c => c.name === name && c.families.indexOf(family) < 0
                                         ? { name: c.name, families: c.families.concat([family]) } : c));
    }
    function removeFromCollection(name, family) {
        saveCollections(collections.map(c => c.name === name ? { name: c.name, families: c.families.filter(f => f !== family) } : c));
    }

    // ---- installing, removing, validating -------------------------------------------------------
    function addFonts() {
        addDialog.open();
    }
    function removeFamily(family) {
        const entry = FontLibrary.families.find(f => f.family === family);
        if (!entry || !entry.anyUser)
            return;
        removeAlert.family = family;
        removeAlert.files = entry.styles.filter(s => s.user).map(s => s.file).filter((f, i, all) => all.indexOf(f) === i);
        removeAlert.open();
    }
    function validateFamily(family) {
        const entry = FontLibrary.families.find(f => f.family === family);
        if (!entry)
            return;
        const files = entry.styles.map(s => s.file).filter((f, i, all) => all.indexOf(f) === i);
        validation.show(FontLibrary.validate(files));
    }
    function validateFiles() {
        validateDialog.open();
    }
    function showInstallWindow(path) {
        const made = installWindow.createObject(null, { path: path, library: window });
        made.show();
        made.raise();
    }

    // ---- the window ---------------------------------------------------------------------------
    title: "Font Book"
    width: prefs.windowWidth
    height: prefs.windowHeight
    minimumWidth: Look.windowMinimumWidth
    minimumHeight: Look.windowMinimumHeight
    visible: openFiles.length === 0
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"

    onClosing: {
        if (visibility !== Window.Maximized) {
            prefs.windowWidth = width;
            prefs.windowHeight = height;
        }
    }

    Component.onCompleted: {
        makeFirstCollections();
        for (const path of openFiles)
            showInstallWindow(path);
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

    readonly property real contentX: prefs.sidebarShown ? Look.sidebarWidth : 0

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
            id: content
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
                sidebar: prefs.sidebarShown ? sidebar : null
                color: Tokens.dark ? Tokens.colors.windowBackground : "#ffffff"
            }

            Item {
                id: views
                x: window.contentX
                y: Look.toolbarHeight
                width: parent.width - x
                height: parent.height - y

                Loader {
                    anchors.fill: parent
                    active: prefs.view === "grid"
                    sourceComponent: FontGrid { host: window }
                }
                Loader {
                    anchors.fill: parent
                    active: prefs.view === "samples"
                    sourceComponent: FontSamples { host: window }
                }
                Loader {
                    anchors.fill: parent
                    active: prefs.view === "list"
                    sourceComponent: FontList { host: window }
                }
                Text {
                    anchors.centerIn: parent
                    visible: window.shownFamilies.length === 0
                    text: window.searchText !== "" ? "No Results" : prefs.section === "mine" ? "No Fonts Installed" : "No Fonts"
                    color: Tokens.colors.labelsTertiary
                    font.pixelSize: 20
                    font.weight: Font.DemiBold
                }
            }

            FontSidebar {
                id: sidebar
                visible: prefs.sidebarShown
                width: Look.sidebarWidth
                height: parent.height
                host: window
            }

            FontToolbar {
                id: toolbar
                width: parent.width
                host: window
                contentX: window.contentX
            }

            WindowControls {
                x: Look.controlsX
                y: Look.controlsCentre - height / 2
            }
        }

        Rectangle {
            anchors.fill: parent
            radius: frame.radius
            color: "transparent"
            border.width: 1
            border.color: Tokens.colors.windowRim
        }
    }

    ResizeEdges { anchors.fill: parent; thickness: Look.resizeEdge }

    Shortcut {
        sequences: [StandardKey.Quit]
        onActivated: Qt.quit()
    }

    // ---- dialogs ------------------------------------------------------------------------------
    FileDialog {
        id: addDialog
        title: "Add Fonts"
        fileMode: FileDialog.OpenFiles
        nameFilters: ["Fonts (*.ttf *.otf *.ttc *.otc *.woff *.woff2 *.pfb *.TTF *.OTF *.TTC)", "All Files (*)"]
        currentFolder: StandardPaths.writableLocation(StandardPaths.DownloadLocation)
        onAccepted: {
            const paths = selectedFiles.map(u => decodeURIComponent(u.toString().replace(/^file:\/\//, "")));
            const checked = FontLibrary.validate(paths);
            if (checked.some(c => c.problems.length > 0)) {
                validation.pending = paths.filter((p, i) => checked[i].problems.length === 0);
                validation.show(checked);
                return;
            }
            const error = FontLibrary.install(paths);
            if (error !== "")
                errorAlert.show(error);
        }
    }
    FileDialog {
        id: validateDialog
        title: "Validate File"
        fileMode: FileDialog.OpenFiles
        nameFilters: ["Fonts (*.ttf *.otf *.ttc *.otc *.woff *.woff2 *.pfb *.TTF *.OTF *.TTC)", "All Files (*)"]
        currentFolder: StandardPaths.writableLocation(StandardPaths.DownloadLocation)
        onAccepted: validation.show(FontLibrary.validate(selectedFiles.map(u => decodeURIComponent(u.toString().replace(/^file:\/\//, "")))))
    }

    Alert {
        id: removeAlert
        property string family
        property var files: []
        title: "Are you sure you want to remove “" + family + "”?"
        message: "The font files will be moved to the Trash. Apps that use the font may show another in its place."
        buttons: ["Cancel", "Remove"]
        defaultButton: 1
        destructiveButton: 1
        onButtonClicked: index => {
            if (index === 1) {
                const error = FontLibrary.remove(files);
                if (error !== "")
                    errorAlert.show(error);
                if (window.selectedFamily === family)
                    window.selectedFamily = "";
            }
        }
    }
    Alert {
        id: errorAlert
        function show(text) {
            title = text;
            open();
        }
        buttons: ["OK"]
        defaultButton: 0
    }
    ValidationSheet {
        id: validation
        host: window
    }

    Component {
        id: installWindow
        InstallWindow {}
    }
}
