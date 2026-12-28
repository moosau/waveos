pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSFiles

// The icon view: every item an icon of 64 (a picture of its content, where there can be
// one) with its name under it, 114 apart across and 130 down, as Files lays them out;
// View Options makes the icons, the spacing and the names larger or smaller, or puts the
// names at the icons' right. In groups (Recents, View > Use Groups) each group is under a
// heading of its own, which stays at the top while its items scroll under it, with Show
// Less to cut the group to one row and Show All to give it back.
FocusScope {
    id: root

    required property FolderModel folder
    required property FileBrowser host
    // Room above the items besides the toolbar's (the trash's bar).
    property real topInset: 0

    readonly property FolderModel activeModel: folder
    readonly property bool grouped: folder.groupBy !== 0
    readonly property real cellWidth: host.iconCellWidth
    readonly property real cellHeight: host.iconCellHeight
    readonly property int columns: Math.max(1, Math.floor(width / cellWidth))
    readonly property Flickable view: grouped ? groupedLoader.item : gridLoader.item

    function selectedUrls() {
        return folder.selectedUrls();
    }
    function ensureVisible(row) {
        if (view)
            view.ensureVisible(row);
    }

    Loader {
        id: gridLoader
        anchors.fill: parent
        active: !root.grouped
        focus: !root.grouped
        sourceComponent: IconGrid {}
        onLoaded: if (root.activeFocus) item.forceActiveFocus()
    }
    Loader {
        id: groupedLoader
        anchors.fill: parent
        active: root.grouped
        focus: root.grouped
        sourceComponent: GroupedIcons {}
        onLoaded: if (root.activeFocus) item.forceActiveFocus()
    }

    // ---- Without groups: a grid ------------------------------------------------------

    component IconGrid: GridView {
        id: grid

        function ensureVisible(row) {
            if (row < 0)
                return;
            const top = Math.floor(row / root.columns) * cellHeight;
            const visibleTop = contentY + Look.toolbarHeight + root.topInset;
            const visibleBottom = contentY + height - bottomMargin;
            if (top < visibleTop)
                contentY = top - Look.toolbarHeight - root.topInset;
            else if (top + cellHeight > visibleBottom)
                contentY = top + cellHeight - height + bottomMargin;
        }

        model: root.folder
        focus: true
        cellWidth: root.cellWidth
        cellHeight: root.cellHeight
        topMargin: Look.toolbarHeight + Look.gridTop + root.topInset
        bottomMargin: 16
        boundsBehavior: Flickable.StopAtBounds
        keyNavigationEnabled: false
        currentIndex: -1
        pixelAligned: true
        cacheBuffer: 2 * root.cellHeight
        highlightFollowsCurrentItem: false
        T.ScrollBar.vertical: ScrollBar {
            topPadding: Look.toolbarHeight + root.topInset + 2
        }

        Keys.onPressed: (event) => root.host.handleKey(event, root.folder, root.columns, grid)

        RubberBand {
            view: grid
            folder: root.folder
            host: root.host
        }

        delegate: Cell {
            view: grid
        }
    }

    // ---- In groups: each under its heading -------------------------------------------

    component GroupedIcons: Flickable {
        id: flick

        readonly property var groups: root.folder.groups
        // The groups cut to one row, by name.
        property var collapsed: ({})
        // Where each group starts in the content, and (last) where the content ends.
        readonly property var tops: {
            const out = [];
            let y = 0;
            for (let i = 0; i < groups.length; ++i) {
                out.push(y);
                const rows = isCollapsed(i) ? 1 : Math.ceil(groups[i].count / root.columns);
                y += Look.groupHeaderHeight + Look.gridTop + rows * root.cellHeight + Look.groupSpacing;
            }
            out.push(y);
            return out;
        }
        // The group whose heading is held at the top, and how far the next one's pushes it up.
        readonly property real shownTop: contentY + topMargin
        readonly property int pinned: {
            let at = 0;
            for (let i = 1; i < groups.length; ++i) {
                if (tops[i] <= shownTop + 0.5)
                    at = i;
            }
            return at;
        }
        readonly property real pinnedPush: pinned + 1 < groups.length ? Math.min(0, tops[pinned + 1] - shownTop - Look.groupHeaderHeight) : 0

        function isCollapsed(group) {
            return groups[group] !== undefined && collapsed[groups[group].title] === true;
        }
        function toggle(group) {
            const next = Object.assign({}, collapsed);
            next[groups[group].title] = !isCollapsed(group);
            collapsed = next;
        }
        function cellY(group, groupRow) {
            return (tops[group] || 0) + Look.groupHeaderHeight + Look.gridTop + Math.floor(groupRow / root.columns) * root.cellHeight;
        }
        function ensureVisible(row) {
            if (row < 0)
                return;
            const at = root.folder.index(row, 0);
            const group = root.folder.data(at, FolderModel.GroupIndexRole);
            const groupRow = root.folder.data(at, FolderModel.GroupRowRole);
            if (isCollapsed(group) && groupRow >= root.columns)
                toggle(group);
            const top = cellY(group, groupRow);
            const visibleTop = contentY + topMargin + Look.groupHeaderHeight;
            const visibleBottom = contentY + height - bottomMargin;
            if (top < visibleTop)
                contentY = Math.max(-topMargin, top - topMargin - Look.groupHeaderHeight - Look.gridTop);
            else if (top + root.cellHeight > visibleBottom)
                contentY = top + root.cellHeight - height + bottomMargin;
        }

        focus: true
        contentWidth: width
        contentHeight: tops[tops.length - 1]
        topMargin: Look.toolbarHeight + root.topInset
        bottomMargin: 16
        boundsBehavior: Flickable.StopAtBounds
        pixelAligned: true
        T.ScrollBar.vertical: ScrollBar {
            topPadding: flick.topMargin + Look.groupHeaderHeight + 2
        }

        Keys.onPressed: (event) => root.host.handleKey(event, root.folder, root.columns, flick)

        // A Flickable starts with its content at its top, under the toolbar: it is put
        // under the toolbar's room, and back there for each folder.
        Component.onCompleted: contentY = -topMargin
        Connections {
            target: root.folder
            function onUrlChanged() {
                flick.collapsed = {};
                flick.contentY = -flick.topMargin;
            }
        }

        RubberBand {
            view: flick
            folder: root.folder
            host: root.host
        }

        Repeater {
            model: root.folder
            delegate: Cell {
                id: placed
                required property int groupIndex
                required property int groupRow
                view: flick
                x: (groupRow % root.columns) * root.cellWidth
                y: flick.cellY(groupIndex, groupRow)
                visible: !flick.isCollapsed(groupIndex) || groupRow < root.columns
            }
        }

        Repeater {
            model: flick.groups
            delegate: GroupHeader {
                required property var modelData
                required property int index
                y: flick.tops[index] || 0
                z: 1
                width: flick.width
                title: modelData.title
                showsToggle: modelData.count > root.columns
                collapsed: flick.isCollapsed(index)
                onToggled: flick.toggle(index)
            }
        }
    }

    // The heading of the group at the top, held there.
    GroupHeader {
        visible: flick !== null && root.folder.groups.length > 0
        // The grouped view, once it is the one loaded.
        readonly property var flick: root.grouped && groupedLoader.item && groupedLoader.item.isCollapsed ? groupedLoader.item : null
        readonly property int group: flick ? flick.pinned : 0
        y: Look.toolbarHeight + root.topInset + (flick ? flick.pinnedPush : 0)
        width: root.width
        title: (root.folder.groups[group] || { title: "" }).title
        showsToggle: (root.folder.groups[group] || { count: 0 }).count > root.columns
        collapsed: flick ? flick.isCollapsed(group) : false
        onToggled: if (flick) flick.toggle(group)
    }

    // ---- An item ---------------------------------------------------------------------

    component Cell: Item {
        id: cell

        required property Flickable view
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
        required property string thumbnail
        required property bool canThumbnail
        required property bool hidden

        readonly property bool isFileCell: true
        readonly property bool labelRight: root.host.labelRight
        readonly property int iconSize: root.host.iconSize
        readonly property bool renaming: root.host.renameUrl !== "" && root.host.renameUrl === url
        readonly property bool thumbShown: root.host.showIconPreview && thumb.status === Image.Ready && thumbnail !== ""
        // Asks for the picture of the content once, when the item is first shown.
        readonly property string thumbKey: canThumbnail && root.host.showIconPreview ? url : ""
        onThumbKeyChanged: if (thumbKey) root.folder.requestThumbnail(index)
        Component.onCompleted: if (thumbKey) root.folder.requestThumbnail(index)

        function hitRect() {
            const left = Math.min(pic.x, label.x);
            const right = Math.max(pic.x + pic.width, label.x + label.width);
            const top = Math.min(pic.y, label.y);
            const bottom = Math.max(pic.y + pic.height, label.y + label.height);
            return Qt.rect(x + left - Look.iconSelectionPad, y + top - Look.iconSelectionPad,
                           right - left + 2 * Look.iconSelectionPad, bottom - top + 2 * Look.iconSelectionPad);
        }

        width: root.cellWidth
        height: root.cellHeight

        // The grey round the icon of a selected item, or of a folder something is dragged
        // over.
        Rectangle {
            x: pic.x - Look.iconSelectionPad
            y: pic.y - Look.iconSelectionPad
            width: pic.width + 2 * Look.iconSelectionPad
            height: pic.height + 2 * Look.iconSelectionPad
            radius: Look.iconSelectionRadius
            color: Tokens.dark ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.07)
            visible: cell.selected || drop.containsDrag
        }

        Item {
            id: pic
            x: cell.labelRight ? Look.iconSelectionPad + 4 : (cell.width - width) / 2
            y: cell.labelRight ? (cell.height - height) / 2 : Look.iconTop
            width: cell.iconSize
            height: cell.iconSize

            Image {
                anchors.fill: parent
                visible: !cell.thumbShown
                source: Look.icon(cell.iconName, cell.isDir)
                sourceSize: Qt.size(2 * cell.iconSize, 2 * cell.iconSize)
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                opacity: cell.hidden ? 0.5 : 1
            }
            // A picture of the content: at most seven eighths of the square tall, on a thin
            // edge.
            Image {
                id: thumb
                anchors.centerIn: parent
                width: parent.width
                height: Math.round(parent.height * 7 / 8)
                source: root.host.showIconPreview ? cell.thumbnail : ""
                visible: cell.thumbShown
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                smooth: true
                mipmap: true
            }
            Rectangle {
                visible: cell.thumbShown
                anchors.centerIn: thumb
                width: thumb.paintedWidth + 2
                height: thumb.paintedHeight + 2
                color: "transparent"
                border.width: 1
                border.color: Tokens.colors.labelsQuinary
                radius: 2
            }
        }

        FileName {
            id: label
            visible: !cell.renaming
            x: cell.labelRight ? pic.x + pic.width + 6 : (cell.width - width) / 2
            y: cell.labelRight ? (cell.height - height) / 2 : pic.y + pic.height + Look.iconLabelGap
            text: cell.name
            selected: cell.selected
            dimmed: cell.hidden
            pixelSize: root.host.textSize
            lineHeight: root.host.labelLine
            leftAligned: cell.labelRight
            maxWidth: root.host.labelWidth
        }

        Loader {
            active: cell.renaming
            x: cell.labelRight ? label.x : (cell.width - width) / 2
            y: label.y - 2
            sourceComponent: RenameField {
                name: cell.name
                isDir: cell.isDir
                centred: !cell.labelRight
                pixelSize: root.host.textSize
                maxWidth: cell.labelRight ? root.host.labelWidth : root.cellWidth + 20
                onAccepted: (value) => root.host.finishRename(cell.url, value)
                onCanceled: root.host.cancelRename()
            }
        }

        MouseArea {
            id: mouse
            x: Math.min(pic.x, label.x) - Look.iconSelectionPad
            y: Math.min(pic.y, label.y) - Look.iconSelectionPad
            width: Math.max(pic.x + pic.width, label.x + label.width) - x + Look.iconSelectionPad
            height: Math.max(pic.y + pic.height, label.y + label.height) - y + 2
            enabled: !cell.renaming
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            preventStealing: true

            property point pressAt
            property bool wasOnlySelected: false
            property bool deferSelect: false
            property bool dragged: false

            onPressed: (event) => {
                cell.view.forceActiveFocus();
                pressAt = Qt.point(event.x, event.y);
                dragged = false;
                deferSelect = false;
                if (event.button === Qt.RightButton) {
                    root.host.showItemMenu(root.folder, cell.index, mapToItem(null, event.x, event.y));
                    return;
                }
                wasOnlySelected = cell.selected && root.folder.selectionCount === 1;
                if (event.modifiers & Qt.ShiftModifier)
                    root.folder.select(cell.index, 2);
                else if (event.modifiers & Qt.ControlModifier)
                    root.folder.select(cell.index, 1);
                else if (cell.selected)
                    deferSelect = true;     // A drag takes the whole selection.
                else
                    root.folder.select(cell.index, 0);
            }
            onPositionChanged: (event) => {
                if (!pressed || dragged || !(pressedButtons & Qt.LeftButton) || !cell.selected)
                    return;
                if (Math.abs(event.x - pressAt.x) + Math.abs(event.y - pressAt.y) < Qt.styleHints.startDragDistance)
                    return;
                dragged = true;
                renameTimer.stop();
                FileOps.startDrag(cell, root.folder.selectedUrls(), cell.iconName, root.folder.selectionCount);
            }
            onReleased: (event) => {
                if (event.button !== Qt.LeftButton || dragged)
                    return;
                if (deferSelect)
                    root.folder.select(cell.index, 0);
                // A click on the name of the one item selected: rename it, after a moment,
                // unless it was a double click.
                const onName = mapToItem(label, event.x, event.y);
                const hit = cell.labelRight ? onName.x >= 0 : onName.y >= 0;
                if (wasOnlySelected && hit && !(event.modifiers & (Qt.ShiftModifier | Qt.ControlModifier)))
                    renameTimer.start();
            }
            onDoubleClicked: (event) => {
                renameTimer.stop();
                if (event.button === Qt.LeftButton)
                    root.host.openRow(root.folder, cell.index, event.modifiers & Qt.ControlModifier);
            }

            Timer {
                id: renameTimer
                interval: 600
                onTriggered: if (cell.selected && root.folder.selectionCount === 1) root.host.startRename()
            }
        }

        DropArea {
            id: drop
            anchors.fill: mouse
            enabled: cell.isDir && !cell.selected
            onEntered: (drag) => {
                if (!drag.hasUrls)
                    drag.accepted = false;
            }
            onDropped: (event) => {
                FileOps.drop(event.urls.map(u => u.toString()), root.folder.urlAt(cell.index), event.proposedAction === Qt.LinkAction ? 3 : 0);
                event.accept(Qt.CopyAction);
            }
        }
    }
}
