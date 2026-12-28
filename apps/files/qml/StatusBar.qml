import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSFiles

// The status bar (View ▸ Show Status Bar): how many items there are, or how many of
// them are selected, and the room left on the disk, small and grey in the middle.
Rectangle {
    id: bar

    required property FileBrowser browser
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
        width: parent.width - (zoom.visible ? 2 * (zoom.width + 20) : 24)
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        font.pixelSize: WindowMetrics.caption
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

    Slider {
        id: zoom
        visible: bar.browser.viewMode === 0 && bar.width >= 440
        anchors.right: parent.right
        anchors.rightMargin: 14
        anchors.verticalCenter: parent.verticalCenter
        width: 80
        controlSize: Design.Small
        Accessible.name: qsTr("Icon Size")
        from: Look.iconSizeMinimum
        to: Look.iconSizeMaximum
        stepSize: 4
        snapMode: T.Slider.SnapAlways
        value: bar.browser.iconSize
        onMoved: bar.browser.setIconSize(value)
    }
}
