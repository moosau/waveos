pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSNotes

// The list of a folder's notes: the folder's name and how
// many notes it has at the top; the pinned notes first, under Pinned, then the others by
// when they were last changed, under Today, Yesterday, Previous 7 Days, Previous 30 Days,
// the months of this year and the years before; each row the note's title in bold, the
// date and the start of its text under it, and its first picture at the right. A tag
// chosen instead of a folder shows the notes with that tag from every folder. The note
// chosen is on Notes' yellow. A note's menu pins, moves, duplicates or deletes it; it can
// be dragged onto a folder. In Recently Deleted each says how many days it has left.
Item {
    id: list

    property int folder: 1
    // A tag to show the notes of (its name, or "*" for All Tags), or "" for the folder's.
    property string tag: ""
    property string search: ""
    property int current: 0
    // Room at the left of the heading (for the traffic lights when the sidebar is hidden).
    property real leftPadding: 0
    readonly property bool searching: search.trim() !== ""
    readonly property int count: model.count
    readonly property string folderName: {
        if (searching)
            return "Search";
        if (tag === "*")
            return "All Tags";
        if (tag !== "") {
            // The tag as the sidebar spells it now (a note may have changed its case).
            const t = store.tags.find(x => x.toLowerCase() === tag.toLowerCase());
            return "#" + (t || tag);
        }
        if (folder === -1)
            return "Recently Deleted";
        const f = store.folders.find(x => x.id === folder);
        return f ? f.name : "Notes";
    }

    signal chosen(int note)
    signal newNoteRequested()
    signal deleteRequested(int note)

    function refresh() {
        // From `search` itself: when the search field changes, its handler runs before
        // `searching` has been worked out again, and a cleared search would show every
        // note once more.
        const searching = search.trim() !== "";
        // Every folder's notes while searching or showing a tag.
        const all = searching || tag !== "";
        const notes = store.notes(all ? -2 : folder, search, searching ? "" : tag);
        const rows = notes.map(n => ({
            noteId: n.id, title: n.title, preview: n.preview, modified: n.modified, pinned: n.pinned,
            deleted: n.deleted, image: n.image, noteFolder: n.folder,
            section: folder === -1 && !all ? "Recently Deleted" : n.pinned ? "Pinned" : store.section(n.modified)
        }));
        // The same notes in the same order (a note's text changed): the rows are changed
        // where they are, so the list does not jump.
        let same = model.count === rows.length;
        for (let i = 0; same && i < rows.length; ++i)
            same = model.get(i).noteId === rows[i].noteId && model.get(i).section === rows[i].section;
        if (same) {
            for (let i = 0; i < rows.length; ++i)
                model.set(i, rows[i]);
        } else {
            model.clear();
            for (const row of rows)
                model.append(row);
        }
        view.currentIndex = rows.findIndex(r => r.noteId === current);
    }
    function indexOfNote(id) {
        for (let i = 0; i < model.count; ++i) {
            if (model.get(i).noteId === id)
                return i;
        }
        return -1;
    }
    function select(index) {
        if (index >= 0 && index < model.count) {
            view.currentIndex = index;
            chosen(model.get(index).noteId);
        }
    }
    function selectFirst() {
        if (model.count > 0)
            select(0);
        else
            chosen(0);
    }
    // After the note chosen has gone (deleted or moved): the one after it, or before it.
    function selectNear(index) {
        refresh();
        select(Math.min(index, model.count - 1));
        if (model.count === 0)
            chosen(0);
    }

    // Once the window has chosen the note it opens with (Main), a change of folder or search
    // chooses the first note of the new list.
    property bool ready: false
    onFolderChanged: if (ready) { refresh(); selectFirst(); }
    onTagChanged: if (ready) { refresh(); selectFirst(); }
    onSearchChanged: if (ready) { refresh(); selectFirst(); }
    Connections {
        target: store
        function onChanged() { list.refresh(); }
    }
    Component.onCompleted: { refresh(); ready = true; }

    ListModel {
        id: model
    }

    // The folder's name and count, with More at the right.
    WindowTitle {
        x: Look.listTitleX + list.leftPadding
        y: Look.toolbarCentre - height / 2
        text: list.folderName
        subtitle: list.count === 1 ? "1 note" : list.count + " notes"
    }
    WindowMover {
        x: 150
        width: parent.width - 150 - Look.barButton - 12
        height: 50
        z: -1
    }

    ListView {
        id: view
        y: 50
        width: parent.width
        height: parent.height - y
        clip: true
        model: model
        focus: true
        boundsBehavior: Flickable.StopAtBounds
        highlightMoveDuration: 0
        keyNavigationEnabled: false
        QQC.ScrollBar.vertical: ScrollBar {}

        Keys.onUpPressed: list.select(Math.max(0, currentIndex - 1))
        Keys.onDownPressed: list.select(Math.min(count - 1, currentIndex + 1))
        Keys.onPressed: event => {
            if ((event.key === Qt.Key_Delete || event.key === Qt.Key_Backspace) && currentIndex >= 0) {
                list.deleteRequested(model.get(currentIndex).noteId);
                event.accepted = true;
            }
        }

        section.property: "section"
        section.delegate: Item {
            id: sectionHead
            required property string section
            // The first is right under the folder's name.
            readonly property bool first: model.count > 0 && model.get(0).section === section
            readonly property real middle: first ? Look.firstSectionMiddle : Look.sectionMiddle
            width: ListView.view.width
            height: first ? Look.firstSectionHeight : Look.sectionHeight
            Text {
                x: Look.sectionX
                y: sectionHead.middle - height / 2
                text: sectionHead.section
                color: Tokens.colors.labelsPrimary
                font.pixelSize: Look.sectionSize
                font.weight: Font.Bold
            }
            Rectangle {
                x: sectionHead.first ? 0 : Look.sectionX
                y: sectionHead.middle + Look.sectionRule
                width: parent.width - x - (sectionHead.first ? 0 : Look.sectionRuleEnd)
                height: 1
                color: Tokens.dark ? Qt.rgba(1, 1, 1, 0.1) : Qt.rgba(0, 0, 0, 0.1)
            }
        }

        delegate: Item {
            id: row
            required property int index
            required property int noteId
            required property string title
            required property string preview
            required property real modified
            required property bool pinned
            required property real deleted
            required property string image
            required property int noteFolder
            readonly property bool chosen: ListView.isCurrentItem
            readonly property bool active: Window.active && view.activeFocus

            width: ListView.view.width
            height: Look.rowHeight + 6

            SquircleRect {
                x: Look.rowInset
                y: 3
                width: parent.width - Look.rowInset - Look.rowEnd
                height: Look.rowHeight
                radius: Look.rowRadius
                visible: row.chosen
                color: row.active || !Window.active ? (Tokens.dark ? Look.selectionDark : Look.selectionLight)
                                                    : (Tokens.dark ? Look.selectionInactiveDark : Look.selectionInactiveLight)
            }
            Column {
                x: Look.rowTextX
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - x - (row.image !== "" ? Look.thumbSize + Look.thumbEnd + 10 : Look.thumbEnd)
                Row {
                    spacing: 4
                    width: parent.width
                    SymbolIcon {
                        visible: row.pinned
                        anchors.verticalCenter: parent.verticalCenter
                        source: Look.sym("notes-pin")
                        size: 12
                        color: Look.yellow
                    }
                    Text {
                        width: parent.width - (row.pinned ? 16 : 0)
                        text: row.title
                        elide: Text.ElideRight
                        color: Tokens.colors.labelsPrimary
                        font.pixelSize: Look.rowTitleSize
                        font.weight: Font.Bold
                    }
                }
                Row {
                    spacing: Look.rowDateGap
                    width: parent.width
                    Text {
                        id: date
                        text: list.folder === -1 && !list.searching ? store.daysLeft(row.deleted) + (store.daysLeft(row.deleted) === 1 ? " day" : " days")
                                                                     : store.shortDate(row.modified)
                        color: Tokens.colors.labelsPrimary
                        font.pixelSize: Look.rowDetailSize
                    }
                    Text {
                        width: parent.width - date.width - Look.rowDateGap
                        text: row.preview !== "" ? row.preview : "No additional text"
                        elide: Text.ElideRight
                        color: Tokens.colors.labelsSecondary
                        font.pixelSize: Look.rowDetailSize
                    }
                }
            }
            Image {
                visible: row.image !== ""
                anchors.right: parent.right
                anchors.rightMargin: Look.thumbEnd
                anchors.verticalCenter: parent.verticalCenter
                width: Look.thumbSize
                height: Look.thumbSize
                source: row.image
                sourceSize: Qt.size(Look.thumbSize * 2, Look.thumbSize * 2)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                Rectangle {
                    anchors.fill: parent
                    color: "transparent"
                    radius: 4
                    border.width: 1
                    border.color: Qt.rgba(0.5, 0.5, 0.5, 0.3)
                }
            }

            MouseArea {
                id: press
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                drag.target: dragProxy
                onPressed: mouse => {
                    view.forceActiveFocus();
                    list.select(row.index);
                    if (mouse.button === Qt.RightButton)
                        menu.popup();
                }
                onReleased: dragProxy.Drag.drop()
            }
            // What is dragged onto a folder: the note, by its id.
            Item {
                id: dragProxy
                width: 1
                height: 1
                Drag.active: press.drag.active
                Drag.keys: ["waveos-note"]
                Drag.mimeData: { "waveos-note": String(row.noteId) }
                Drag.dragType: Drag.Automatic
            }

            Menu {
                id: menu
                popupType: T.Popup.Window
                MenuItem {
                    visible: row.deleted === 0
                    height: visible ? implicitHeight : 0
                    text: row.pinned ? "Unpin Note" : "Pin Note"
                    onTriggered: store.setPinned(row.noteId, !row.pinned)
                }
                MenuItem {
                    visible: row.deleted > 0
                    height: visible ? implicitHeight : 0
                    text: "Recover"
                    onTriggered: {
                        const at = row.index;
                        store.recoverNote(row.noteId);
                        list.selectNear(at);
                    }
                }
                MenuItem {
                    visible: row.deleted === 0
                    height: visible ? implicitHeight : 0
                    text: "Duplicate Note"
                    onTriggered: store.duplicateNote(row.noteId)
                }
                MenuSeparator {}
                Menu {
                    id: moveMenu
                    title: "Move to"
                    popupType: T.Popup.Window
                    Instantiator {
                        model: store.folders
                        delegate: MenuItem {
                            required property var modelData
                            text: modelData.name
                            enabled: modelData.id !== row.noteFolder || row.deleted > 0
                            onTriggered: {
                                const at = row.index;
                                store.moveNote(row.noteId, modelData.id);
                                list.selectNear(at);
                            }
                        }
                        onObjectAdded: (index, object) => moveMenu.insertItem(index, object)
                        onObjectRemoved: (index, object) => moveMenu.removeItem(object)
                    }
                }
                MenuSeparator {}
                MenuItem {
                    text: row.deleted > 0 ? "Delete Immediately" : "Delete"
                    onTriggered: list.deleteRequested(row.noteId)
                }
            }
        }
    }

    Text {
        anchors.centerIn: view
        visible: model.count === 0
        text: list.searching ? "No Results" : "No Notes"
        color: Tokens.colors.labelsTertiary
        font.pixelSize: 15
        font.weight: Font.DemiBold
    }
}
