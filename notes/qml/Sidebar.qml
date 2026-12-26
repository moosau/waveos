pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSNotes

// Notes' sidebar: the design system's sidebar glass with New Folder and the button that
// hides it at its top right, and under "On My Computer" the folders, each with how many notes it
// has, the one showing on a grey pill with its symbol and name in Notes' yellow;
// Recently Deleted after them while it has notes, and under Tags a chip for every tag
// written in the notes, All Tags first, the one showing on the pale yellow of a chosen
// note. A folder's menu renames or deletes it; a note dragged onto a folder moves there.
SidebarPanel {
    id: sidebar

    // The folder showing (Store.DeletedFolder, -1, for Recently Deleted).
    property int current: 1
    // The tag showing: a tag's name, "" while a folder is, or "*" for All Tags.
    property string tag: ""
    // The folder being renamed, or 0.
    property int renaming: 0

    signal chosen(int folder)
    signal tagChosen(string tag)
    signal hideRequested()
    signal noteDropped(int note, int folder)

    showsControls: false

    function newFolder() {
        const id = store.createFolder(store.freeFolderName());
        chosen(id);
        renaming = id;
    }

    // A tag under Tags: a grey chip with its name after #, or All Tags; the one showing
    // on the pale yellow of a chosen note, as Notes has it. A name too long for the sidebar
    // is cut with an ellipsis, the whole of it in the tooltip. The chips fade in a window
    // not in use, as the rest of the sidebar does.
    component TagChip: T.AbstractButton {
        id: chip
        property string tag

        readonly property bool chosen: sidebar.tag.toLowerCase() === tag.toLowerCase()

        implicitWidth: Math.min(inner.implicitWidth + 2 * Look.chipPadding, sidebar.width - 32)
        implicitHeight: Look.chipHeight
        leftPadding: Look.chipPadding
        rightPadding: Look.chipPadding
        focusPolicy: Qt.NoFocus
        opacity: sidebar.windowActive ? 1 : 0.55
        text: tag === "*" ? "All Tags" : "#" + tag
        onClicked: sidebar.tagChosen(tag)

        contentItem: Item {
            id: inner
            implicitWidth: label.implicitWidth
            implicitHeight: label.implicitHeight

            Text {
                id: label
                anchors.fill: parent
                text: chip.text
                font.pixelSize: 13
                color: Tokens.colors.labelsPrimary
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
            }
        }
        background: Rectangle {
            radius: Look.chipRadius
            color: chip.chosen ? (Tokens.dark ? Look.selectionDark : Look.selectionLight)
                               : (Tokens.dark ? Qt.rgba(1, 1, 1, 0.11) : Qt.rgba(0, 0, 0, 0.18))
            opacity: chip.down ? 0.8 : 1
        }
        ToolTip {
            visible: chip.hovered
            text: chip.text
            // A long name wraps rather than making a strip wider than the sidebar.
            width: Math.min(implicitWidth, 260)
            // Centred under a chip that has room for it; one wider than its chip hangs
            // from the chip's left instead of running back out of the sidebar.
            x: width <= parent.width ? (parent.width - width) / 2 : 0
        }
    }

    Item {
        width: parent.width
        height: Look.rowsTop - sidebar.look.margin - sidebar.look.padding[0]

        WindowMover {
            anchors.fill: parent
        }
        // Two 36-point circles of glass on the sidebar's glass, as macOS 26/27 draws Notes'
        // New Folder and sidebar buttons: their middles 46 apart (158 and 204 in from the
        // window's left), the sidebar's 32 in from the glass's right edge.
        Row {
            anchors.right: parent.right
            anchors.rightMargin: 6
            y: Look.toolbarCentre - sidebar.look.margin - sidebar.look.padding[0] - height / 2
            spacing: 10
            GlassButton {
                id: newFolderButton

                style: GlassButton.Glass
                symbol: Look.sym("notes-folder-new")
                symbolSize: 21
                onClicked: sidebar.newFolder()

                ToolTip {
                    visible: newFolderButton.hovered
                    text: "New Folder  ⌃⇧N"
                }
            }
            // The design system's macOS sidebar toggle (SF Symbols' sidebar.left): the
            // rounded window with its filled-in column, divider and three rows.
            SidebarToggle {
                shown: true
                hideLabel: "Hide Sidebar"
                shortcutText: "⌃⌥S"
                onToggleRequested: sidebar.hideRequested()
            }
        }
    }

    SidebarSectionHeader {
        width: parent.width
        height: Look.headerHeight
        bottomPadding: Look.headerFoot
        topPadding: height - bottomPadding - look.titleFont.lineHeight
        text: "On My Computer"
        faint: true
        showsDisclosure: false
    }

    Repeater {
        // The folders, then Recently Deleted while it has notes.
        model: store.folders.map(f => Object.assign({ symbol: "notes-folder" }, f))
                    .concat(store.deletedCount > 0 ? [{ id: -1, name: "Recently Deleted", count: store.deletedCount, symbol: "notes-trash" }] : [])

        delegate: SidebarItem {
            id: row
            required property var modelData
            readonly property int folder: modelData.id
            readonly property string name: modelData.name
            readonly property int count: modelData.count
            readonly property string symbol: modelData.symbol
            readonly property bool current: sidebar.current === folder
            readonly property bool active: Window.active

            width: parent ? parent.width : 0
            text: sidebar.renaming === folder ? "" : name
            detail: sidebar.renaming === folder ? "" : String(count)
            icon.source: Look.sym(symbol)
            implicitHeight: Look.folderRowHeight
            faintSelection: true
            symbolSize: Look.folderSymbol
            leadCentre: Look.folderSymbolCentre
            labelInset: Look.folderNameX
            rightPadding: Look.folderCountEnd
            // A folder keeps Notes' yellow symbol while it is not chosen; Recently Deleted
            // is grey. Chosen, a folder's name is yellow too, as Notes has it.
            iconColor: folder >= 0 && active ? Look.yellow : Tokens.colors.labelsSecondary
            selectionColor: folder >= 0 ? Look.yellow : Tokens.colors.labelsPrimary
            highlighted: current || drop.containsDrag
            onClicked: if (sidebar.renaming !== folder) sidebar.chosen(folder)
            onDoubleClicked: if (folder > 1 && sidebar.renaming !== folder) sidebar.renaming = folder

            TapHandler {
                acceptedButtons: Qt.RightButton
                onTapped: if (row.folder >= 0 && sidebar.renaming !== row.folder) menu.popup()
            }

            TextField {
                id: rename
                x: Look.folderNameX - 6
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - x - 14
                visible: sidebar.renaming === row.folder
                onVisibleChanged: if (visible) {
                    text = row.name;
                    forceActiveFocus();
                    selectAll();
                }
                onAccepted: {
                    store.renameFolder(row.folder, text);
                    sidebar.renaming = 0;
                }
                onActiveFocusChanged: if (!activeFocus && visible) {
                    store.renameFolder(row.folder, text);
                    sidebar.renaming = 0;
                }
                Keys.onEscapePressed: sidebar.renaming = 0
            }

            DropArea {
                id: drop
                anchors.fill: parent
                keys: ["waveos-note"]
                onDropped: drag => sidebar.noteDropped(parseInt(drag.getDataAsString("waveos-note")), row.folder)
            }
            Menu {
                id: menu
                popupType: T.Popup.Window
                MenuItem {
                    text: "Rename Folder"
                    enabled: row.folder > 1
                    onTriggered: sidebar.renaming = row.folder
                }
                MenuItem {
                    text: "Delete Folder"
                    enabled: row.folder > 1
                    onTriggered: {
                        store.deleteFolder(row.folder);
                        sidebar.chosen(1);
                    }
                }
                MenuSeparator {}
                MenuItem {
                    text: "New Folder"
                    onTriggered: sidebar.newFolder()
                }
            }
        }
    }

    // The tags the notes have, as Notes lists them: All Tags first, then a chip for each,
    // alphabetically.
    SidebarSectionHeader {
        width: parent.width
        height: visible ? Look.headerHeight : 0
        bottomPadding: Look.headerFoot
        topPadding: Math.max(0, height - bottomPadding - look.titleFont.lineHeight)
        visible: store.tags.length > 0
        text: "Tags"
        faint: true
        showsDisclosure: false
    }

    Item {
        width: parent.width
        height: visible ? chips.implicitHeight + 14 : 0
        visible: store.tags.length > 0

        Flow {
            id: chips
            x: 16
            y: 5.5
            width: parent.width - 32
            spacing: Look.chipGap

            Repeater {
                model: ["*"].concat(store.tags)

                delegate: TagChip {
                    required property var modelData
                    tag: String(modelData)
                }
            }
        }
    }
}
