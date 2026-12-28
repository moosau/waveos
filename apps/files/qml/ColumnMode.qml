pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSFiles

// The column view: a column for each folder from the home folder (or the disk) down to
// the one shown, the folder chosen in each selected, and after the last, when a file is
// selected there, a preview of it. ← and → go from column to column.
Item {
    id: root

    required property FolderModel folder
    required property FileBrowser host
    // The column the keys and the selection are in.
    property int activeColumn: 0

    readonly property FolderModel activeModel: {
        // itemAt() says nothing when the columns change: their count does.
        const made = columns.count;
        const pane = made > 0 ? columns.itemAt(Math.min(activeColumn, made - 1)) : null;
        return pane ? pane.folderModel : null;
    }

    function selectedUrls() {
        const model = activeModel;
        return model ? model.selectedUrls() : [];
    }
    function ensureVisible(row) {
        const pane = columns.itemAt(activeColumn);
        if (pane)
            pane.ensureVisible(row);
    }

    // The folders the columns show, from the top down.
    function wantedPath() {
        const url = host.currentUrl;
        if (!url.startsWith("file:"))
            return [{ url: url, name: host.title }];
        const all = FileOps.pathTo(url);
        const home = FileOps.homeUrl;
        let start = 0;
        for (let i = 0; i < all.length; ++i) {
            if (all[i].url === home)
                start = i;
        }
        return all.slice(start);
    }
    // Keeps the columns that are still wanted (they keep their scrolling and selection),
    // drops the rest and adds what is new.
    function sync() {
        const path = wantedPath();
        let same = 0;
        while (same < path.length && same < paths.count && paths.get(same).url === path[same].url)
            ++same;
        while (paths.count > same)
            paths.remove(paths.count - 1);
        for (let i = same; i < path.length; ++i)
            paths.append({ url: path[i].url, name: path[i].name });
        for (let k = 0; k < paths.count - 1; ++k) {
            const pane = columns.itemAt(k);
            if (pane)
                pane.selectChild(paths.get(k + 1).url);
        }
        activeColumn = Math.min(activeColumn, paths.count - 1);
        Qt.callLater(() => strip.contentX = Math.max(0, strip.contentWidth - strip.width));
    }

    Connections {
        target: root.host
        function onCurrentUrlChanged() { root.sync(); }
    }
    Component.onCompleted: {
        sync();
        activeColumn = Math.max(0, paths.count - 1);
        // What was selected in the other view stays selected.
        const chosen = folder.selectedUrls();
        const last = columns.itemAt(paths.count - 1);
        if (last && chosen.length > 0)
            last.folderModel.selectUrls(chosen);
    }

    ListModel {
        id: paths
    }

    // Choosing in column `k`: a folder opens in the next column, a file shows its
    // preview after this one.
    function chose(k, model, row) {
        activeColumn = k;
        if (model.selectionCount !== 1 || row < 0)
            return;
        const url = model.urlAt(row);
        if (model.isDirAt(row))
            host.go(url);
        else if (paths.get(k).url !== host.currentUrl)
            host.go(paths.get(k).url);
    }

    Keys.onPressed: (event) => {
        const pane = columns.itemAt(root.activeColumn);
        if (!pane)
            return;
        const model = pane.folderModel;
        const ctrl = event.modifiers & Qt.ControlModifier;
        if (!ctrl && (event.key === Qt.Key_Up || event.key === Qt.Key_Down)) {
            const n = model.count;
            if (n > 0) {
                let row = model.currentRow;
                row = row < 0 ? 0 : Math.max(0, Math.min(n - 1, row + (event.key === Qt.Key_Down ? 1 : -1)));
                model.select(row, event.modifiers & Qt.ShiftModifier ? 2 : 0);
                pane.ensureVisible(row);
                root.chose(root.activeColumn, model, row);
            }
            event.accepted = true;
            return;
        }
        if (event.key === Qt.Key_Right && !ctrl) {
            const next = columns.itemAt(root.activeColumn + 1);
            if (next && next.folderModel.count > 0) {
                root.activeColumn += 1;
                if (next.folderModel.selectionCount === 0) {
                    next.folderModel.select(0, 0);
                    root.chose(root.activeColumn, next.folderModel, 0);
                }
            }
            event.accepted = true;
            return;
        }
        if (event.key === Qt.Key_Left && !ctrl) {
            if (root.activeColumn > 0) {
                model.clearSelection();
                const up = paths.get(root.activeColumn).url;
                root.activeColumn -= 1;
                root.host.go(up);
            }
            event.accepted = true;
            return;
        }
        root.host.handleKey(event, model, 1, pane);
    }

    Flickable {
        id: strip
        anchors.fill: parent
        contentWidth: lane.width
        contentHeight: height
        flickableDirection: Flickable.HorizontalFlick
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        T.ScrollBar.horizontal: ScrollBar {}
        // The deepest column (and the preview) is always in view.
        onContentWidthChanged: contentX = Math.max(0, contentWidth - width)

        Row {
            id: lane
            y: Look.toolbarHeight
            height: strip.height - Look.toolbarHeight

            Repeater {
                id: columns
                model: paths

                delegate: Item {
                    id: pane

                    required property int index
                    required property string url
                    readonly property alias folderModel: listing
                    readonly property bool active: root.activeColumn === index

                    function selectChild(child) {
                        listing.selectUrls([child]);
                    }
                    function ensureVisible(row) {
                        list.ensureVisible(row);
                    }

                    width: Look.columnWidth
                    height: lane.height

                    FolderModel {
                        id: listing
                        url: pane.url
                        showHidden: root.host.showHidden
                        sortColumn: root.host.sortColumn
                        sortOrder: root.host.sortOrder
                        foldersFirst: root.host.foldersFirst
                    }

                    ListView {
                        id: list
                        anchors.fill: parent
                        anchors.rightMargin: 1
                        model: listing
                        topMargin: 4
                        bottomMargin: 8
                        boundsBehavior: Flickable.StopAtBounds
                        keyNavigationEnabled: false
                        currentIndex: -1
                        pixelAligned: true
                        T.ScrollBar.vertical: ScrollBar {}

                        function ensureVisible(row) {
                            const top = row * Look.columnRowHeight;
                            if (top < contentY + topMargin)
                                contentY = top - topMargin;
                            else if (top + Look.columnRowHeight > contentY + height - bottomMargin)
                                contentY = top + Look.columnRowHeight - height + bottomMargin;
                        }

                        RubberBand {
                            view: list
                            folder: listing
                            host: root.host
                            dropUrl: listing.isVirtual || listing.isTrash ? "" : pane.url
                            onPressed: root.activeColumn = pane.index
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
                            Accessible.onPressAction: root.host.openRow(listing, index, false)
                            required property bool hidden

                            readonly property bool isFileCell: true
                            readonly property bool renaming: root.host.renameUrl !== "" && root.host.renameUrl === url
                            function hitRect() {
                                return Qt.rect(x, y, width, height);
                            }

                            width: ListView.view.width
                            height: Look.columnRowHeight
                            text: renaming ? "" : name
                            icon.source: Look.icon(iconName, isDir)
                            highlighted: selected || drop.containsDrag
                            windowActive: pane.active && (Tokens.alwaysActive || Window.active)
                            leftPadding: Tokens.listLooks.row.inset + 6
                            rightPadding: Tokens.listLooks.row.trailingInset + (isDir ? 14 : 0)
                            opacity: hidden ? 0.6 : 1

                            Glyph {
                                visible: row.isDir
                                anchors.right: parent.right
                                anchors.rightMargin: Tokens.listLooks.row.trailingInset + 6
                                anchors.verticalCenter: parent.verticalCenter
                                name: "chevronRight"
                                size: 9
                                weight: Font.Bold
                                color: row.highlighted && row.windowActive ? Tokens.colors.labelsWhite : Tokens.colors.labelsSecondary
                            }

                            Loader {
                                active: row.renaming
                                x: row.leftPadding + Tokens.listLooks.row.iconSize + row.spacing - 5
                                anchors.verticalCenter: parent.verticalCenter
                                sourceComponent: RenameField {
                                    name: row.name
                                    isDir: row.isDir
                                    maxWidth: row.width - row.leftPadding - 40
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
                                property bool dragged: false

                                onPressed: (event) => {
                                    root.forceActiveFocus();
                                    root.activeColumn = pane.index;
                                    pressAt = Qt.point(event.x, event.y);
                                    dragged = false;
                                    if (event.button === Qt.RightButton) {
                                        root.host.showItemMenu(listing, row.index, mapToItem(null, event.x, event.y));
                                        return;
                                    }
                                    if (event.modifiers & Qt.ShiftModifier)
                                        listing.select(row.index, 2);
                                    else if (event.modifiers & Qt.ControlModifier)
                                        listing.select(row.index, 1);
                                    else if (!row.selected || listing.selectionCount > 1)
                                        listing.select(row.index, 0);
                                    root.chose(pane.index, listing, row.index);
                                }
                                onPositionChanged: (event) => {
                                    if (!pressed || dragged || !(pressedButtons & Qt.LeftButton))
                                        return;
                                    if (Math.abs(event.x - pressAt.x) + Math.abs(event.y - pressAt.y) < Qt.styleHints.startDragDistance)
                                        return;
                                    dragged = true;
                                    FileOps.startDrag(row, listing.selectedUrls(), row.iconName, listing.selectionCount);
                                }
                                onDoubleClicked: (event) => {
                                    if (event.button === Qt.LeftButton && !row.isDir)
                                        FileOps.open([listing.urlAt(row.index)]);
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
                                    FileOps.drop(event.urls.map(u => u.toString()), listing.urlAt(row.index), event.proposedAction === Qt.LinkAction ? 3 : 0);
                                    event.accept(Qt.CopyAction);
                                }
                            }
                        }
                    }

                    // The line between one column and the next.
                    Rectangle {
                        anchors.right: parent.right
                        width: 1
                        height: parent.height
                        color: Tokens.colors.labelsQuinary
                    }
                }
            }

            // The file selected in the last column, large, with what it is.
            Item {
                id: preview
                readonly property FolderModel last: {
                    const made = columns.count;
                    const pane = made > 0 ? columns.itemAt(made - 1) : null;
                    return pane ? pane.folderModel : null;
                }
                readonly property var item: {
                    if (!last || last.selectionCount !== 1)
                        return null;
                    const row = last.currentRow;
                    if (row < 0 || last.isDirAt(row) || !last.isSelected(row))
                        return null;
                    return last.itemAt(row);
                }
                visible: item !== null
                width: Look.previewWidth
                height: lane.height

                Column {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 24
                    width: parent.width - 32
                    spacing: 6

                    Image {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 160
                        height: 160
                        source: preview.item ? (preview.item.thumbnail || Look.icon(preview.item.iconName, preview.item.isDir)) : ""
                        sourceSize: Qt.size(320, 320)
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                    }
                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WrapAnywhere
                        maximumLineCount: 3
                        elide: Text.ElideMiddle
                        text: preview.item ? preview.item.name : ""
                        font.pixelSize: WindowMetrics.body
                        font.weight: Font.DemiBold
                        color: Tokens.colors.labelsPrimary
                    }
                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: preview.item ? preview.item.kind + (preview.item.sizeText ? " – " + preview.item.sizeText : "") : ""
                        font.pixelSize: WindowMetrics.caption
                        color: Tokens.colors.labelsSecondary
                    }
                    Item { width: 1; height: 8 }
                    Text {
                        width: parent.width
                        text: "Information"
                        font.pixelSize: WindowMetrics.caption
                        font.weight: Font.DemiBold
                        color: Tokens.colors.labelsPrimary
                    }
                    Repeater {
                        model: preview.item ? [["Created", preview.item.createdShort], ["Modified", preview.item.modifiedShort]] : []
                        Row {
                            required property var modelData
                            width: parent.width
                            Text {
                                width: parent.width * 0.32
                                text: parent.modelData[0]
                                font.pixelSize: WindowMetrics.caption
                                color: Tokens.colors.labelsSecondary
                            }
                            Text {
                                width: parent.width * 0.68
                                horizontalAlignment: Text.AlignRight
                                elide: Text.ElideRight
                                text: parent.modelData[1]
                                font.pixelSize: WindowMetrics.caption
                                color: Tokens.colors.labelsPrimary
                            }
                        }
                    }
                }
            }
        }
    }
}
