import QtQuick
import WaveOS.Design
import WaveOSFiles

// The status bar (View ▸ Show Status Bar): how many items there are, or how many of
// them are selected, and the room left on the disk, small and grey in the middle.
Rectangle {
    id: bar

    property FolderModel folder: null
    property real freeSpace: -1

    height: Look.statusBarHeight
    color: Tokens.colors.windowBackground

    Rectangle {
        width: parent.width
        height: 1
        color: Tokens.colors.labelsQuinary
    }

    Text {
        anchors.centerIn: parent
        width: parent.width - 24
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        font.pixelSize: 11
        color: Tokens.colors.labelsSecondary
        text: {
            if (!bar.folder)
                return "";
            const n = bar.folder.count;
            let shown = bar.folder.selectionCount > 0 ? bar.folder.selectionCount + " of " + n + " selected"
                      : n === 1 ? "1 item" : n + " items";
            if (bar.freeSpace >= 0)
                shown += ", " + FileOps.formatSize(bar.freeSpace) + " available";
            return shown;
        }
    }
}
