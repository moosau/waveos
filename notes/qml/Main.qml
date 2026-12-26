pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import QtQuick.Dialogs
import QtQuick.Templates as T
import QtCore
import WaveOS.Design
import WaveOSNotes

// Notes' window: the folders on the sidebar's glass at the left (the traffic
// lights on it), the folder's notes in a list beside it, a hairline, and the note chosen
// in the editor with the toolbar over it. The window draws its own frame, with the design
// system's corners and shadow.
Window {
    id: window

    width: Look.windowWidth
    height: Look.windowHeight
    minimumWidth: Look.windowMinimumWidth
    minimumHeight: Look.windowMinimumHeight
    visible: true
    title: editor.hasNote ? (editor.note.title || "New Note") : "Notes"
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"

    property alias sidebarShown: prefs.sidebarShown

    Settings {
        id: prefs
        property int folder: 1
        property string tag: ""
        property int note: 0
        property bool sidebarShown: true
    }

    function newNote() {
        if (list.searching)
            editor.search = "";
        // A note made while a tag or Recently Deleted is showing goes in Notes, and the
        // folder shows again.
        const folder = prefs.tag !== "" || prefs.folder < 0 ? 1 : prefs.folder;
        editor.save();
        const id = store.createNote(folder);
        prefs.tag = "";
        prefs.folder = folder;
        list.current = id;
        list.refresh();
        editor.load(id);
        prefs.note = id;
        editor.focusText();
    }
    function newFolder() {
        prefs.sidebarShown = true;
        sidebar.newFolder();
    }
    function deleteNote(id) {
        if (id <= 0)
            return;
        editor.save();
        const at = Math.max(0, list.indexOfNote(id));
        if (id === editor.noteId)
            editor.load(0);
        store.deleteNote(id);
        list.selectNear(at);
    }
    function togglePin() {
        store.setPinned(editor.noteId, !editor.note.pinned);
        editor.note = store.note(editor.noteId);
    }
    function duplicateNote() {
        editor.save();
        const id = store.duplicateNote(editor.noteId);
        list.current = id;
        list.refresh();
        editor.load(id);
    }
    function paste() {
        const item = window.activeFocusItem;
        if (item === editor.textEdit && store.clipboardHasImage() && !editor.deleted)
            editor.pastePicture();
        else if (item && typeof item.paste === "function")
            item.paste();
    }
    function addLink() {
        linkSheet.ask(editor.textEdit.selectedText !== "");
    }
    function exportNote(kind) {
        if (kind === "attach") {
            attachDialog.open();
            return;
        }
        editor.save();
        exportDialog.kind = kind;
        const name = (editor.note.title || "Note").replace(/[\/\\:]/g, "-").slice(0, 80);
        exportDialog.selectedFile = StandardPaths.writableLocation(StandardPaths.DocumentsLocation) + "/" + name + (kind === "pdf" ? ".pdf" : ".txt");
        exportDialog.nameFilters = kind === "pdf" ? ["PDF (*.pdf)"] : ["Plain Text (*.txt)"];
        exportDialog.open();
    }

    Connections {
        target: door
        function onActivated() {
            window.show();
            window.raise();
            window.requestActivate();
        }
        function onNewNoteRequested() {
            window.show();
            window.raise();
            window.requestActivate();
            // Once the window is in front, so the note has the keyboard.
            Qt.callLater(window.newNote);
        }
    }
    // Started with --new: a note in the folder shown, as File > New Note makes one.
    Component.onCompleted: if (startNew) Qt.callLater(window.newNote)
    onClosing: editor.save()
    Component.onDestruction: editor.save()

    Binding {
        target: Tokens
        property: "dark"
        value: forcedAppearance === "dark"
        when: forcedAppearance === "dark" || forcedAppearance === "light"
    }

    AppMenuBar {
        host: window
        editor: editor
    }
    Shortcut {
        sequences: [StandardKey.Quit]
        onActivated: { editor.save(); Qt.quit(); }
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
                // The glass's hole follows the sidebar while it slides out or in.
                sidebar: sidebar.visible ? sidebar : null
            }

            // Showing or hiding the sidebar slides the glass out to the window's left (and
            // in again), as Notes does: the note list and editor ride along with it.
            Sidebar {
                id: sidebar
                visible: prefs.sidebarShown || x > -width
                x: prefs.sidebarShown ? 0 : -width
                width: Look.sidebarWidth
                height: parent.height

                Behavior on x { NumberAnimation { duration: Motion.spatial; easing.type: Motion.outCubic } }
                current: list.searching || prefs.tag !== "" ? 0 : prefs.folder
                tag: list.searching ? "" : prefs.tag
                onChosen: folder => {
                    editor.search = "";
                    prefs.folder = folder;
                    prefs.tag = "";
                }
                onTagChosen: tag => {
                    editor.search = "";
                    prefs.tag = tag;
                }
                onHideRequested: prefs.sidebarShown = false
                onNoteDropped: (note, folder) => {
                    editor.save();
                    if (folder === -1)
                        window.deleteNote(note);
                    else
                        store.moveNote(note, folder);
                }
            }

            NoteList {
                id: list
                x: prefs.sidebarShown ? Look.sidebarWidth + 2 : 0
                width: Look.listWidth + (prefs.sidebarShown ? 0 : 60)
                height: parent.height
                folder: prefs.folder
                tag: prefs.tag
                search: editor.search
                current: prefs.note
                // Room for the traffic lights, the sidebar's button (a 36-point circle at
                // 84) and 12 after it, when the sidebar is hidden.
                leftPadding: prefs.sidebarShown ? 0 : 122

                Behavior on x { NumberAnimation { duration: Motion.spatial; easing.type: Motion.outCubic } }
                Behavior on width { NumberAnimation { duration: Motion.spatial; easing.type: Motion.outCubic } }
                Behavior on leftPadding { NumberAnimation { duration: Motion.spatial; easing.type: Motion.outCubic } }
                onChosen: note => {
                    if (note !== editor.noteId)
                        editor.load(note);
                    prefs.note = note;
                    list.current = note;
                }
                onDeleteRequested: note => window.deleteNote(note)
                Component.onCompleted: {
                    list.refresh();
                    if (prefs.note > 0 && store.note(prefs.note).id !== undefined && list.indexOfNote(prefs.note) >= 0)
                        list.select(list.indexOfNote(prefs.note));
                    else
                        list.selectFirst();
                }
            }

            Rectangle {
                x: list.x + list.width
                width: 1
                height: parent.height
                color: Tokens.dark ? Qt.rgba(1, 1, 1, 0.1) : Qt.rgba(0, 0, 0, 0.1)
            }

            Editor {
                id: editor
                x: list.x + list.width + 1
                width: parent.width - x
                height: parent.height
                onNewNoteRequested: window.newNote()
                onDeleteRequested: note => window.deleteNote(note)
                onExportRequested: kind => window.exportNote(kind)
                onTagFilterRequested: tag => {
                    editor.search = "";
                    prefs.tag = tag;
                }
            }

            WindowControls {
                x: Look.controlsX
                y: Look.controlsCentre - height / 2
            }
            // With the sidebar hidden, its button beside the traffic lights brings it back:
            // a 36-point circle of glass with the same macOS sidebar.left symbol.
            SidebarToggle {
                visible: !prefs.sidebarShown
                x: 84
                y: Look.toolbarCentre - height / 2
                shown: false
                showLabel: "Show Sidebar"
                shortcutText: "⌃⌥S"
                side: "auto"
                onToggleRequested: prefs.sidebarShown = true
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

    LinkSheet {
        id: linkSheet
        parent: content
        document: editor.document
        onDone: editor.focusText()
    }

    FileDialog {
        id: exportDialog
        property string kind: "pdf"
        fileMode: FileDialog.SaveFile
        title: kind === "pdf" ? "Export as PDF" : "Export as Text"
        onAccepted: {
            const ok = kind === "pdf" ? store.exportPdf(editor.noteId, selectedFile.toString())
                                      : store.exportText(editor.noteId, selectedFile.toString());
            if (!ok) {
                failure.title = "The note couldn't be exported.";
                failure.open();
            }
        }
    }
    FileDialog {
        id: attachDialog
        fileMode: FileDialog.OpenFiles
        title: "Attach File"
        currentFolder: StandardPaths.writableLocation(StandardPaths.PicturesLocation)
        onAccepted: editor.attachFiles(selectedFiles)
    }

    Alert {
        id: failure
        parent: content
        buttons: ["OK"]
    }

    // Every edge and corner resizes the window.
    ResizeEdges { anchors.fill: parent; thickness: Look.resizeEdge }
}
