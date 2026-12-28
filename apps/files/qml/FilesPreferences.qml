import QtCore
import QtQuick
import WaveOSFiles

Settings {
    category: "Window"
    property int windowWidth: Look.windowWidth
    property int windowHeight: Look.windowHeight
    property real sidebarWidth: Look.sidebarWidth
    property int viewMode: 0
    property bool showHidden: false
    property bool showSidebar: true
    property bool showPathBar: true
    property bool showStatusBar: true
    property bool foldersFirst: false
    property int sortColumn: 0
    property int sortOrder: Qt.AscendingOrder
    // View > Use Groups, and what by (FolderModel.groupBy); Recents has its own, in
    // groups by the date things were opened at first.
    property bool useGroups: false
    property int groupBy: 1
    property bool recentsUseGroups: true
    property int recentsGroupBy: 2
    // View Options, for the icon view.
    property int iconSize: Look.iconSize
    property int homeIconSize: 0
    property int gridSpacing: Look.gridSpacingDefault
    property int textSize: Look.iconLabelSize
    property bool labelRight: false
    property bool showIconPreview: true
    // Window > Show Tab Bar: the bar even with one tab.
    property bool showTabBar: false
}
