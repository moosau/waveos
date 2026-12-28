pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSFiles

// The gallery view (^4), as WaveOS has it: the file selected shown large, a strip of every
// item's picture along the foot to go through them with the arrows or a click, and at the
// right what the file is: its name, kind and size, and when it was made and changed.
Item {
    id: gallery

    required property FolderModel folder
    required property FileBrowser host
    property real topInset: 0

    readonly property FolderModel activeModel: folder
    // The one shown: the selection's current item, or the first.
    readonly property int shownRow: folder.count === 0 ? -1 : folder.currentRow >= 0 ? folder.currentRow : 0
    readonly property var shownItem: {
        folder.selectionCount;
        folder.count;
        return shownRow >= 0 ? folder.itemAt(shownRow) : null;
    }

    function selectedUrls() {
        return folder.selectedUrls();
    }
    function ensureVisible(row) {
        strip.positionViewAtIndex(row, ListView.Contain);
    }
    function stop() {
        big.stop();
    }

    // With nothing selected, the first is: there is always one to show.
    Component.onCompleted: if (folder.count > 0 && folder.selectionCount === 0) folder.select(0, 0)
    Connections {
        target: gallery.folder
        function onCountChanged() {
            if (gallery.folder.count > 0 && gallery.folder.selectionCount === 0)
                gallery.folder.select(0, 0);
        }
    }

    focus: true
    Keys.onPressed: (event) => {
        // Along the strip, the arrows go from one to the next either way.
        const shift = event.modifiers & Qt.ShiftModifier;
        const step = event.key === Qt.Key_Right || event.key === Qt.Key_Down ? 1
                   : event.key === Qt.Key_Left || event.key === Qt.Key_Up ? -1 : 0;
        if (step !== 0 && !(event.modifiers & Qt.ControlModifier) && folder.count > 0) {
            const row = Math.max(0, Math.min(folder.count - 1, (folder.currentRow < 0 ? 0 : folder.currentRow) + step));
            folder.select(row, shift ? 2 : 0);
            gallery.ensureVisible(row);
            event.accepted = true;
            return;
        }
        gallery.host.handleKey(event, gallery.folder, 1, gallery);
    }

    // The file, large.
    FilePreview {
        id: big
        x: Look.galleryPadding
        y: Look.toolbarHeight + gallery.topInset + Look.galleryPadding
        width: info.x - x - Look.galleryPadding
        height: strip.y - y - Look.galleryPadding
        item: gallery.shownItem
        onePage: true
        onItemChanged: stop()
    }

    // What it is, at the right.
    Item {
        id: info
        x: parent.width - width
        y: Look.toolbarHeight + gallery.topInset
        width: Look.galleryInfoWidth
        height: strip.y - y
        visible: gallery.shownItem !== null

        Rectangle {
            width: 1
            height: parent.height
            color: Tokens.colors.labelsQuinary
        }
        Column {
            x: Look.galleryInfoPadding
            y: Look.galleryInfoPadding
            width: parent.width - 2 * Look.galleryInfoPadding
            spacing: 4

            Text {
                width: parent.width
                wrapMode: Text.WrapAnywhere
                maximumLineCount: 3
                elide: Text.ElideMiddle
                text: gallery.shownItem ? gallery.shownItem.name : ""
                font.pixelSize: Tokens.title3Regular.pixelSize
                font.weight: Font.Bold
                color: Tokens.colors.labelsPrimary
            }
            Text {
                width: parent.width
                text: !gallery.shownItem ? "" : gallery.shownItem.kind
                    + (gallery.shownItem.sizeText ? " – " + gallery.shownItem.sizeText : "")
                font.pixelSize: WindowMetrics.caption
                color: Tokens.colors.labelsSecondary
            }
            Item { width: 1; height: 12 }
            Text {
                text: "Information"
                font.pixelSize: WindowMetrics.body
                font.weight: Font.Bold
                color: Tokens.colors.labelsPrimary
            }
            Item { width: 1; height: 2 }
            Repeater {
                model: !gallery.shownItem ? [] : [
                    ["Created", gallery.shownItem.createdShort],
                    ["Modified", gallery.shownItem.modifiedShort],
                    ["Where", gallery.shownItem.where]
                ].filter(r => r[1])
                Item {
                    required property var modelData
                    width: parent.width
                    height: 22
                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: 1
                        color: Tokens.colors.labelsQuinary
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: parent.modelData[0]
                        font.pixelSize: WindowMetrics.caption
                        color: Tokens.colors.labelsSecondary
                    }
                    Text {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width * 0.62
                        horizontalAlignment: Text.AlignRight
                        elide: Text.ElideMiddle
                        text: parent.modelData[1]
                        font.pixelSize: WindowMetrics.caption
                        color: Tokens.colors.labelsPrimary
                    }
                }
            }
        }
    }

    // Every item's picture, in a strip along the foot.
    ListView {
        id: strip
        x: Look.galleryPadding
        y: parent.height - height - Look.galleryStripBottom
        width: parent.width - 2 * Look.galleryPadding
        height: Look.galleryStripHeight
        orientation: ListView.Horizontal
        spacing: Look.galleryStripGap
        model: gallery.folder
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        keyNavigationEnabled: false
        T.ScrollBar.horizontal: ScrollBar {}

        delegate: Item {
            id: cell
            required property int index
            required property string url
            required property bool isDir
            required property string iconName
            required property bool selected
            Accessible.role: Accessible.ListItem
            Accessible.name: FileOps.fileName(url)
            Accessible.selectable: true
            Accessible.selected: selected
            Accessible.description: isDir ? qsTr("Folder") : qsTr("File")
            Accessible.onPressAction: gallery.host.openRow(gallery.folder, index, false)
            required property string thumbnail
            required property bool canThumbnail
            readonly property bool thumbShown: thumb.status === Image.Ready && thumbnail !== ""
            readonly property string thumbKey: canThumbnail ? url : ""
            onThumbKeyChanged: if (thumbKey) gallery.folder.requestThumbnail(index)
            Component.onCompleted: if (thumbKey) gallery.folder.requestThumbnail(index)

            width: Look.galleryStripHeight
            height: Look.galleryStripHeight

            // The one shown is marked, the others plain.
            Rectangle {
                anchors.fill: parent
                radius: Look.iconSelectionRadius
                color: cell.selected ? (Tokens.dark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.09)) : "transparent"
                border.width: cell.index === gallery.shownRow ? 2 : 0
                border.color: Tokens.colors.accent
            }
            Image {
                anchors.fill: parent
                anchors.margins: 6
                visible: !cell.thumbShown
                source: Look.icon(cell.iconName, cell.isDir)
                sourceSize: Qt.size(2 * width, 2 * height)
                fillMode: Image.PreserveAspectFit
                asynchronous: true
            }
            Image {
                id: thumb
                anchors.fill: parent
                anchors.margins: 6
                visible: cell.thumbShown
                source: cell.thumbnail
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                mipmap: true
            }
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onPressed: (event) => {
                    gallery.forceActiveFocus();
                    if (event.button === Qt.RightButton) {
                        if (!cell.selected)
                            gallery.folder.select(cell.index, 0);
                        gallery.host.showItemMenu(gallery.folder, cell.index, mapToItem(null, event.x, event.y));
                        return;
                    }
                    gallery.folder.select(cell.index, event.modifiers & Qt.ShiftModifier ? 2 : event.modifiers & Qt.ControlModifier ? 1 : 0);
                }
                onDoubleClicked: (event) => gallery.host.openRow(gallery.folder, cell.index, event.modifiers & Qt.ControlModifier)
            }
        }
    }
}
