pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSNotes

// The note chosen, and Notes' toolbar above it: New Note on a circle of
// glass; Format (Aa), Checklist, Table and Attachment together; Share and More; the search
// field at the right. Under them the date the note was last changed, and the note's text,
// which is kept as it is typed (a moment after the typing stops, and when another note is
// chosen or the window closes). A checklist's boxes are drawn round and tick with a click;
// pictures come in by pasting or dropping them, and other files dropped become links to
// them. A tag written in the text sits on the pale yellow Notes gives it, and a click on
// it offers to show the notes with that tag or take the tag out. In Recently Deleted a
// note cannot be changed until it is recovered.
Item {
    id: editor

    property int noteId: 0
    property var note: ({})
    readonly property bool deleted: (note.deleted || 0) > 0
    readonly property bool hasNote: noteId > 0
    property alias search: searchField.text
    // The toolbar's search field is open (macOS 26/27 Notes keeps it as a circular
    // magnifier button until it is clicked, then expands it into the pill).
    property bool searchOpen: false
    readonly property alias document: doc
    readonly property alias textEdit: text
    // The tags in the text, as Notes draws them: a pale yellow pill behind each, deepens
    // under the pointer, and a click on one asks whether to filter by it or take it out.
    property int tagRevision: 0
    property int hoveredTagStart: -1
    readonly property var tagHits: {
        tagRevision;
        noteId;
        text.contentHeight;
        text.width;
        const hits = store.tagRanges(doc.plainText()).map(range => {
            const segments = [];
            // A tag on one line is one pill; one that wraps gets a pill per line.
            for (let i = 0; i < range.length; ++i) {
                const r = text.positionToRectangle(range.start + i);
                const line = Math.round(r.y);
                const last = segments[segments.length - 1];
                if (last && last.y === line) {
                    last.right = r.x + r.width;
                } else {
                    segments.push({ y: line, left: r.x, right: r.x + r.width, height: r.height });
                }
            }
            return { name: range.name, start: range.start, length: range.length, segments: segments };
        });
        return hits;
    }

    signal newNoteRequested()
    signal deleteRequested(int note)
    signal exportRequested(string kind)
    signal linkRequested()
    signal tagFilterRequested(string tag)

    function load(id) {
        save();
        // A note left with nothing in it goes, as in Notes.
        if (noteId > 0 && noteId !== id && !deleted && doc.plainText().trim() === "") {
            const empty = noteId;
            noteId = 0;
            store.deleteNote(empty);
            store.deleteNote(empty);
        }
        noteId = id;
        note = id > 0 ? store.note(id) : {};
        doc.load(note.html || "");
        text.cursorPosition = 0;
        flick.contentY = 0;
        hoveredTagStart = -1;
    }
    function save() {
        saving.stop();
        if (noteId > 0 && !deleted && store.saveNote(noteId, doc.html(), doc.plainText()))
            note = store.note(noteId);
    }
    function focusText() {
        text.forceActiveFocus();
    }
    function focusSearch() {
        searchOpen = true;
        Qt.callLater(function() {
            searchField.forceActiveFocus();
            searchField.selectAll();
        });
    }
    // Closes the search field (Esc on an empty field, or a click away from an empty
    // one) and empties the search, as Notes does.
    function closeSearch() {
        searchOpen = false;
        searchField.clear();
        focusText();
    }
    function pastePicture() {
        const url = store.saveClipboardImage();
        if (url !== "")
            doc.insertImage(url, text.width);
        return url !== "";
    }
    function attachFiles(urls) {
        for (const u of urls) {
            const url = u.toString();
            const local = store.importFile(url);
            if (local === "")
                continue;
            if (/\.(png|jpe?g|gif|webp|bmp|svg|tiff?)$/i.test(url))
                doc.insertImage(local, text.width);
            else
                doc.setLink(local, decodeURIComponent(url.split("/").pop()));
        }
    }
    function removeTag(start, length) {
        if (start < 0 || length <= 0 || deleted)
            return;
        text.remove(start, start + length);
    }

    Timer {
        id: saving
        interval: 700
        onTriggered: editor.save()
    }

    NoteDocument {
        id: doc
        document: text.textDocument
        cursorPosition: text.cursorPosition
        selectionStart: text.selectionStart
        selectionEnd: text.selectionEnd
        bodySize: Look.bodySize
        linkColor: Tokens.dark ? "#FFD60A" : "#C88A00"
        onEdited: if (!editor.deleted) saving.restart()
        onCursorMoved: position => text.cursorPosition = position
    }
    Connections {
        target: doc
        function onFormatChanged() { editor.tagRevision++ }
    }

    // ---- the toolbar -------------------------------------------------------------------
    WindowMover {
        width: parent.width
        height: 50
    }
    Row {
        x: Look.barX
        y: Look.toolbarCentre - height / 2
        spacing: Look.barGap

        BarButton {
            symbol: "notes-compose"
            tip: "New Note"
            onClicked: editor.newNoteRequested()
        }
        ToolbarGroup {
            controlSize: Design.Large
            ToolbarButton {
                id: formatButton
                width: Look.barButtonWidth
                controlSize: Design.Large
                focusPolicy: Qt.NoFocus
                enabled: editor.hasNote && !editor.deleted
                text: "Aa"
                font.pixelSize: 17
                onClicked: formatPopover.open()
                ToolTip { visible: formatButton.hovered; text: "Format" }
            }
            BarButton {
                width: Look.barButtonWidth
                symbol: "notes-checklist"
                tip: "Checklist"
                enabled: editor.hasNote && !editor.deleted
                onClicked: { doc.toggleList(NoteDocument.Checklist); editor.focusText(); }
            }
            BarButton {
                width: Look.barButtonWidth
                symbol: "notes-table"
                tip: "Table"
                enabled: editor.hasNote && !editor.deleted
                onClicked: { doc.insertTable(3, 3); editor.focusText(); }
            }
            BarButton {
                width: Look.barButtonWidth
                symbol: "notes-attach"
                tip: "Attachment"
                enabled: editor.hasNote && !editor.deleted
                onClicked: editor.exportRequested("attach")
            }
        }
        ToolbarGroup {
            controlSize: Design.Large
            BarButton {
                id: shareButton
                width: Look.barButtonWidth
                symbol: "share"
                tip: "Share"
                enabled: editor.hasNote
                onClicked: shareMenu.popup(shareButton, 0, shareButton.height + 6)
            }
            BarButton {
                id: moreButton
                width: Look.barButtonWidth
                symbol: "notes-more"
                tip: "More"
                enabled: editor.hasNote
                onClicked: moreMenu.popup(moreButton, 0, moreButton.height + 6)
            }
        }
    }
    // Search, at the toolbar's right: a 36-point circle of glass with the magnifying glass
    // until it is opened; then the pill grows out of it (right-aligned), takes the keys with
    // Notes' amber focus ring, and filters the note list as it is typed. Up/Down move
    // through the notes, and Escape empties it first, then closes it.
    ToolbarButton {
        id: searchButton

        // Hidden while the field is open, and while the field is still folding back into it.
        visible: !editor.searchOpen && searchField.width <= 36.5
        anchors.right: parent.right
        anchors.rightMargin: Look.barEnd
        y: Look.toolbarCentre - height / 2
        controlSize: Design.Large
        glyph: "magnifier"
        glyphSize: 17
        glyphWeight: Font.Normal
        focusPolicy: Qt.NoFocus
        onClicked: {
            editor.searchOpen = true;
            Qt.callLater(function() {
                searchField.forceActiveFocus();
            });
        }
        ToolTip {
            visible: searchButton.hovered
            text: "Search"
        }
    }
    SearchField {
        id: searchField

        readonly property real openWidth: Math.max(120, Math.min(Look.searchWidth, parent.width - 380))

        visible: editor.searchOpen || width > 36
        anchors.right: parent.right
        anchors.rightMargin: Look.barEnd
        y: Look.toolbarCentre - height / 2
        width: editor.searchOpen ? openWidth : 36
        controlSize: Design.Large
        toolbar: true
        // Notes' search field is ringed in its amber while it is typed in (Apple's Notes
        // screenshots, macOS 26/27), not the system accent.
        focusColor: Look.yellow
        placeholderText: "Search"

        Behavior on width { NumberAnimation { duration: Motion.spatial; easing.type: Motion.outCubic } }
        onActiveFocusChanged: if (!activeFocus && text === "" && !searchButton.hovered) editor.searchOpen = false
        // As macOS: the first Escape empties the field (results come back), a second
        // closes the search and gives the note the keys again.
        Keys.onEscapePressed: {
            if (searchField.clearFirst()) {
                // Emptied; the keys stay in the field.
            } else {
                editor.searchOpen = false;
                editor.focusText();
            }
        }
    }

    Menu {
        id: shareMenu
        popupType: T.Popup.Window
        MenuItem { text: "Export as PDF…"; onTriggered: editor.exportRequested("pdf") }
        MenuItem { text: "Export as Text…"; onTriggered: editor.exportRequested("text") }
        MenuSeparator {}
        MenuItem { text: "Copy Note"; onTriggered: { editor.save(); store.copyText(editor.noteId); } }
    }
    Menu {
        id: moreMenu
        popupType: T.Popup.Window
        MenuItem {
            text: editor.note.pinned ? "Unpin Note" : "Pin Note"
            enabled: !editor.deleted
            onTriggered: { store.setPinned(editor.noteId, !editor.note.pinned); editor.note = store.note(editor.noteId); }
        }
        MenuItem {
            text: "Duplicate Note"
            enabled: !editor.deleted
            onTriggered: { editor.save(); store.duplicateNote(editor.noteId); }
        }
        MenuSeparator {}
        MenuItem { text: "Check All"; enabled: doc.listKind === NoteDocument.Checklist; onTriggered: doc.checkAll(true) }
        MenuItem { text: "Uncheck All"; enabled: doc.listKind === NoteDocument.Checklist; onTriggered: doc.checkAll(false) }
        MenuSeparator {}
        MenuItem { text: "Delete Note"; onTriggered: editor.deleteRequested(editor.noteId) }
    }

    Menu {
        id: tagMenu
        property string tag: ""
        property int start: 0
        property int length: 0
        popupType: T.Popup.Window
        MenuItem { text: "Filter by #" + tagMenu.tag; onTriggered: editor.tagFilterRequested(tagMenu.tag) }
        MenuItem { text: "Remove Tag"; enabled: !editor.deleted; onTriggered: editor.removeTag(tagMenu.start, tagMenu.length) }
    }

    FormatPopover {
        id: formatPopover
        target: formatButton
        document: doc
        onDone: editor.focusText()
    }

    // ---- the note ----------------------------------------------------------------------
    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        y: Look.dateCentre - height / 2
        visible: editor.hasNote
        text: editor.hasNote ? store.longDate(editor.note.modified || 0) : ""
        color: Look.dateInk
        font.pixelSize: 12
    }

    // Recently Deleted: a note there is read, not changed, until recovered.
    Rectangle {
        id: deletedBar
        visible: editor.deleted
        x: Look.textInset
        y: 50
        width: parent.width - 2 * Look.textInset
        height: visible ? 34 : 0
        radius: 8
        color: Qt.rgba(Tokens.colors.controlFill.r, Tokens.colors.controlFill.g, Tokens.colors.controlFill.b, 0.06)
        Text {
            x: 12
            anchors.verticalCenter: parent.verticalCenter
            text: "Recently deleted notes can't be edited."
            color: Tokens.colors.labelsSecondary
            font.pixelSize: 13
        }
        PushButton {
            anchors.right: parent.right
            anchors.rightMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            text: "Recover"
            onClicked: {
                store.recoverNote(editor.noteId);
                editor.note = store.note(editor.noteId);
            }
        }
    }

    Flickable {
        id: flick
        x: 0
        y: Look.textTop + (editor.deleted ? 20 : 0)
        width: parent.width
        height: parent.height - y
        visible: editor.hasNote
        clip: true
        contentWidth: width
        contentHeight: text.height + 40
        boundsBehavior: Flickable.StopAtBounds
        QQC.ScrollBar.vertical: ScrollBar {}

        function ensureVisible(r) {
            if (contentY >= r.y)
                contentY = r.y;
            else if (contentY + height <= r.y + r.height)
                contentY = r.y + r.height - height;
        }

        // The tags' pills, behind the text they name.
        Item {
            x: text.x
            y: text.y
            width: text.width
            height: text.height

            Repeater {
                model: editor.tagHits

                delegate: Item {
                    id: tag
                    required property var modelData

                    Repeater {
                        model: tag.modelData.segments

                        Rectangle {
                            required property var modelData
                            x: modelData.left - 3
                            y: modelData.y + 1
                            width: modelData.right - modelData.left + 6
                            height: modelData.height - 2
                            radius: height / 2
                            color: {
                                const base = Tokens.dark ? Look.selectionDark : Look.selectionLight;
                                if (editor.hoveredTagStart !== tag.modelData.start)
                                    return base;
                                return Tokens.dark ? Qt.lighter(base, 1.25) : Qt.darker(base, 1.06);
                            }
                        }
                    }
                }
            }
        }

        TextEdit {
            id: text
            x: Look.textInset
            width: flick.width - 2 * Look.textInset
            height: Math.max(implicitHeight, flick.height - 20)
            textFormat: TextEdit.RichText
            wrapMode: TextEdit.Wrap
            readOnly: editor.deleted
            selectByMouse: true
            persistentSelection: true
            color: Look.textInk
            selectionColor: Qt.rgba(Look.yellow.r, Look.yellow.g, Look.yellow.b, 0.45)
            selectedTextColor: Look.textInk
            font.pixelSize: Look.bodySize
            onCursorRectangleChanged: flick.ensureVisible(cursorRectangle)

            // Bold, italic, paste and the rest are the menus' (AppMenuBar), with their keys.
            Keys.onPressed: event => {
                if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && !(event.modifiers & Qt.ShiftModifier)) {
                    if (doc.handleReturn())
                        event.accepted = true;
                } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
                    if (doc.indent(event.key === Qt.Key_Backtab || (event.modifiers & Qt.ShiftModifier) ? -1 : 1))
                        event.accepted = true;
                }
            }

            // A click on a link opens it, as in Notes.
            TapHandler {
                acceptedButtons: Qt.LeftButton
                onTapped: if (text.hoveredLink !== "") Qt.openUrlExternally(text.hoveredLink)
                cursorShape: text.hoveredLink !== "" ? Qt.PointingHandCursor : Qt.IBeamCursor
            }

            // Each table's lines: a hairline round every cell, worked out from where the
            // cells' text is (the text itself draws none).
            Repeater {
                model: doc.tables
                Item {
                    id: grid
                    required property var modelData
                    readonly property var lines: {
                        text.contentHeight;
                        text.width;
                        const t = modelData;
                        const pad = (t.padding || 6) + 1;
                        const xs = [];
                        const ys = [];
                        let bottom = 0;
                        for (const cell of t.cells) {
                            const first = text.positionToRectangle(cell.first);
                            const last = text.positionToRectangle(cell.last);
                            xs[cell.column] = Math.min(xs[cell.column] === undefined ? 1e9 : xs[cell.column], first.x - pad);
                            ys[cell.row] = Math.min(ys[cell.row] === undefined ? 1e9 : ys[cell.row], first.y - pad);
                            bottom = Math.max(bottom, last.y + last.height + pad);
                        }
                        return { xs: xs, ys: ys, left: xs[0] || 0, right: text.width - 1, top: ys[0] || 0, bottom: bottom };
                    }
                    Repeater {
                        model: grid.lines.ys.concat([grid.lines.bottom])
                        Rectangle {
                            required property real modelData
                            x: grid.lines.left
                            y: Math.round(modelData)
                            width: grid.lines.right - grid.lines.left
                            height: 1
                            color: Tokens.colors.labelsQuaternary !== undefined ? Tokens.colors.labelsQuaternary : Qt.rgba(0.5, 0.5, 0.5, 0.4)
                        }
                    }
                    Repeater {
                        model: grid.lines.xs.concat([grid.lines.right])
                        Rectangle {
                            required property real modelData
                            x: Math.round(modelData)
                            y: grid.lines.top
                            width: 1
                            height: grid.lines.bottom - grid.lines.top
                            color: Tokens.colors.labelsQuaternary !== undefined ? Tokens.colors.labelsQuaternary : Qt.rgba(0.5, 0.5, 0.5, 0.4)
                        }
                    }
                }
            }

            // The checklist's boxes: round, empty, or Notes' yellow with a tick; over the
            // list's own marks, in the margin left of each item.
            Repeater {
                model: doc.checkItems
                Item {
                    id: box
                    required property var modelData
                    readonly property rect at: { text.contentHeight; text.width; return text.positionToRectangle(modelData.position); }
                    x: at.x - 26
                    y: at.y
                    width: 24
                    height: at.height
                    Rectangle {
                        anchors.fill: parent
                        color: Tokens.colors.windowBackground
                    }
                    Rectangle {
                        anchors.centerIn: parent
                        width: 18
                        height: 18
                        radius: 9
                        color: box.modelData.checked ? Look.yellow : "transparent"
                        border.width: box.modelData.checked ? 0 : 1.3
                        border.color: Tokens.colors.labelsTertiary
                        Glyph {
                            anchors.centerIn: parent
                            width: 11
                            height: 11
                            visible: box.modelData.checked
                            name: "check"
                            color: "white"
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        enabled: !editor.deleted
                        onClicked: {
                            doc.toggleCheck(box.modelData.position);
                            saving.restart();
                        }
                    }
                }
            }
        }

        // A click on a tag's pill asks whether to filter by the tag or take it out. This
        // sits over the text, so the click reaches the tag and not the note behind it.
        Item {
            x: text.x
            y: text.y
            width: text.width
            height: text.height

            Repeater {
                model: editor.tagHits

                delegate: Item {
                    id: hit
                    required property var modelData

                    Repeater {
                        model: hit.modelData.segments

                        MouseArea {
                            required property var modelData
                            x: modelData.left - 3
                            y: modelData.y + 1
                            width: modelData.right - modelData.left + 6
                            height: modelData.height - 2
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: editor.hoveredTagStart = hit.modelData.start
                            onExited: if (editor.hoveredTagStart === hit.modelData.start) editor.hoveredTagStart = -1
                            onClicked: mouse => {
                                editor.hoveredTagStart = -1;
                                tagMenu.tag = hit.modelData.name;
                                tagMenu.start = hit.modelData.start;
                                tagMenu.length = hit.modelData.length;
                                const p = mapToItem(editor, mouse.x, mouse.y);
                                tagMenu.popup(editor, p.x, p.y + 4);
                            }
                        }
                    }
                }
            }
        }
    }

    // Pictures and files dropped on the note.
    DropArea {
        anchors.fill: flick
        enabled: editor.hasNote && !editor.deleted
        onDropped: drop => {
            if (drop.hasUrls) {
                text.cursorPosition = text.positionAt(drop.x - text.x, drop.y + flick.contentY - text.y);
                editor.attachFiles(drop.urls);
                drop.accept();
            }
        }
    }

    Column {
        anchors.centerIn: parent
        visible: !editor.hasNote
        spacing: 6
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "No Note Selected"
            color: Tokens.colors.labelsTertiary
            font.pixelSize: 17
            font.weight: Font.DemiBold
        }
    }
}
