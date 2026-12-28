pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSFiles

// The list view: a row an item (the design system's ListItem), its name with a small icon
// and then Date Modified, Size and Kind under the columns' headings, which sort the list
// when clicked. A folder opens in place with its disclosure triangle (or →, and ← closes
// it).
FocusScope {
    id: root

    required property FolderModel folder
    required property FileBrowser host
    property real topInset: 0

    readonly property FolderModel activeModel: folder
    // The columns after the name give up room first when the window is narrow, as
    // Files's do, down to what their texts need.
    readonly property real dateWidth: Math.round(Math.max(120, Math.min(Look.dateColumnWidth, width * 0.24)))
    readonly property real sizeWidth: Math.round(Math.max(66, Math.min(Look.sizeColumnWidth, width * 0.11)))
    readonly property real kindWidth: Math.round(Math.max(84, Math.min(Look.kindColumnWidth, width * 0.18)))
    readonly property real secondaryWidth: dateWidth + sizeWidth + kindWidth
    readonly property real trailing: Tokens.listLooks.row.trailingInset
    readonly property real headerHeight: Tokens.listLooks.columnHeader["first.plain"].height

    function selectedUrls() {
        return folder.selectedUrls();
    }
    function ensureVisible(row) {
        list.ensureVisible(row);
    }

    ListView {
        id: list
        anchors.fill: parent
        model: root.folder
        focus: true
        topMargin: Look.toolbarHeight + root.topInset + root.headerHeight
        bottomMargin: 12
        boundsBehavior: Flickable.StopAtBounds
        keyNavigationEnabled: false
        currentIndex: -1
        highlightFollowsCurrentItem: false
        pixelAligned: true
        cacheBuffer: 10 * Look.listRowHeight
        T.ScrollBar.vertical: ScrollBar {
            topPadding: list.topMargin + 2
        }

        // In groups (View > Use Groups) each group is under a heading of its own.
        section.property: root.folder.groupBy !== 0 ? "section" : ""
        section.criteria: ViewSection.FullString
        section.delegate: GroupHeader {
            required property string section
            width: list.width
            large: false
            title: section
        }

        function ensureVisible(row) {
            if (row < 0)
                return;
            const shown = itemAtIndex(row);
            if (!shown) {
                positionViewAtIndex(row, ListView.Contain);
                return;
            }
            const top = shown.y;
            if (top < contentY + topMargin)
                contentY = top - topMargin;
            else if (top + Look.listRowHeight > contentY + height - bottomMargin)
                contentY = top + Look.listRowHeight - height + bottomMargin;
        }

        Keys.onPressed: (event) => {
            const row = root.folder.currentRow;
            if (event.key === Qt.Key_Right && !(event.modifiers & Qt.ControlModifier) && root.folder.isDirAt(row)) {
                root.folder.setExpanded(row, true);
                event.accepted = true;
                return;
            }
            if (event.key === Qt.Key_Left && !(event.modifiers & Qt.ControlModifier) && row >= 0) {
                root.folder.setExpanded(row, false);
                event.accepted = true;
                return;
            }
            root.host.handleKey(event, root.folder, 1, list);
        }

        RubberBand {
            view: list
            folder: root.folder
            host: root.host
        }

        delegate: ListItem {
            id: row

            required property int index
            required property string name
            required property string url
            required property string iconName
            required property bool isDir
            required property bool selected
            Accessible.role: Accessible.ListItem
            Accessible.name: name
            Accessible.selectable: true
            Accessible.selected: selected
            Accessible.description: isDir ? qsTr("Folder") : qsTr("File")
            Accessible.onPressAction: root.host.openRow(root.folder, index, false)
            required property string modifiedText
            required property string sizeText
            required property string kind
            required level
            required property bool hidden
            // Whether the folder is open in place: the model's, set by the view.
            required expanded
            // The row's own disclosure triangle turns `expanded` over; the model follows.
            onExpandedChanged: {
                const listed = root.folder.data(root.folder.index(index, 0), FolderModel.ExpandedRole) === true;
                if (expanded !== listed)
                    root.folder.setExpanded(index, expanded);
            }

            readonly property bool isFileCell: true
            readonly property bool renaming: root.host.renameUrl !== "" && root.host.renameUrl === url
            readonly property real textX: leftPadding + (expandable || level > 0 ? Tokens.listLooks.row.disclosureWidth + spacing : 0)
                                          + Tokens.listLooks.row.iconSize + spacing

            function hitRect() {
                return Qt.rect(x, y, width, height);
            }

            width: ListView.view.width
            height: Look.listRowHeight
            text: renaming ? "" : name
            icon.source: Look.icon(iconName, isDir)
            columns: [modifiedText, sizeText, kind]
            columnWidths: [root.dateWidth, root.sizeWidth, root.kindWidth]
            alternate: index % 2 === 1
            highlighted: selected || drop.containsDrag
            expandable: isDir && !root.folder.isVirtual
            opacity: hidden ? 0.6 : 1

            Loader {
                active: row.renaming
                x: row.textX - 5
                anchors.verticalCenter: parent.verticalCenter
                sourceComponent: RenameField {
                    name: row.name
                    isDir: row.isDir
                    pixelSize: 13
                    maxWidth: list.width - root.secondaryWidth - row.textX - 16
                    onAccepted: (value) => root.host.finishRename(row.url, value)
                    onCanceled: root.host.cancelRename()
                }
            }

            MouseArea {
                anchors.fill: parent
                enabled: !row.renaming
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                preventStealing: true

                property point pressAt
                property bool deferSelect: false
                property bool dragged: false
                property bool wasOnlySelected: false

                onPressed: (event) => {
                    list.forceActiveFocus();
                    pressAt = Qt.point(event.x, event.y);
                    dragged = false;
                    deferSelect = false;
                    if (event.button === Qt.RightButton) {
                        root.host.showItemMenu(root.folder, row.index, mapToItem(null, event.x, event.y));
                        return;
                    }
                    // The disclosure triangle.
                    if (row.expandable && event.x >= row.indicator.x - 4 && event.x <= row.indicator.x + row.indicator.width + 4) {
                        root.folder.setExpanded(row.index, !row.expanded);
                        return;
                    }
                    wasOnlySelected = row.selected && root.folder.selectionCount === 1;
                    if (event.modifiers & Qt.ShiftModifier)
                        root.folder.select(row.index, 2);
                    else if (event.modifiers & Qt.ControlModifier)
                        root.folder.select(row.index, 1);
                    else if (row.selected)
                        deferSelect = true;
                    else
                        root.folder.select(row.index, 0);
                }
                onPositionChanged: (event) => {
                    if (!pressed || dragged || !(pressedButtons & Qt.LeftButton) || !row.selected)
                        return;
                    if (Math.abs(event.x - pressAt.x) + Math.abs(event.y - pressAt.y) < Qt.styleHints.startDragDistance)
                        return;
                    dragged = true;
                    renameTimer.stop();
                    FileOps.startDrag(row, root.folder.selectedUrls(), row.iconName, root.folder.selectionCount);
                }
                onReleased: (event) => {
                    if (event.button !== Qt.LeftButton || dragged)
                        return;
                    if (deferSelect)
                        root.folder.select(row.index, 0);
                    if (wasOnlySelected && event.x >= row.textX && event.x < row.width - root.secondaryWidth
                        && !(event.modifiers & (Qt.ShiftModifier | Qt.ControlModifier)))
                        renameTimer.start();
                }
                onDoubleClicked: (event) => {
                    renameTimer.stop();
                    if (event.button === Qt.LeftButton && !(row.expandable && event.x <= row.indicator.x + row.indicator.width + 4))
                        root.host.openRow(root.folder, row.index, event.modifiers & Qt.ControlModifier);
                }

                Timer {
                    id: renameTimer
                    interval: 600
                    onTriggered: if (row.selected && root.folder.selectionCount === 1) root.host.startRename()
                }
            }

            DropArea {
                id: drop
                anchors.fill: parent
                enabled: row.isDir && !row.selected
                onEntered: (drag) => {
                    if (!drag.hasUrls)
                        drag.accepted = false;
                }
                onDropped: (event) => {
                    FileOps.drop(event.urls.map(u => u.toString()), root.folder.urlAt(row.index), event.proposedAction === Qt.LinkAction ? 3 : 0);
                    event.accept(Qt.CopyAction);
                }
            }
        }
    }

    // The columns' headings, above the rows, under the toolbar.
    Rectangle {
        y: Look.toolbarHeight + root.topInset
        width: parent.width
        height: root.headerHeight
        color: Tokens.colors.windowBackground

        Row {
            anchors.fill: parent

            ColumnHeader {
                first: true
                width: parent.width - root.secondaryWidth - root.trailing
                text: "Name"
                sorted: root.host.sortColumn === 0
                sortOrder: root.host.sortOrder
                onClicked: root.host.sortBy(0)
            }
            ColumnHeader {
                width: root.dateWidth
                text: "Date Modified"
                sorted: root.host.sortColumn === 1
                sortOrder: root.host.sortOrder
                onClicked: root.host.sortBy(1)
            }
            ColumnHeader {
                width: root.sizeWidth
                text: "Size"
                sorted: root.host.sortColumn === 2
                sortOrder: root.host.sortOrder
                onClicked: root.host.sortBy(2)
            }
            ColumnHeader {
                width: root.kindWidth + root.trailing
                text: "Kind"
                sorted: root.host.sortColumn === 3
                sortOrder: root.host.sortOrder
                onClicked: root.host.sortBy(3)
            }
        }
    }
}
