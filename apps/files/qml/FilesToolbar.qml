pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design
import WaveOSFiles

// Files's toolbar, over the top of the folder: Back and Forward on one capsule of glass
// and the folder's name after them; at the end the view button (icons, list, columns, gallery),
// the group and sort button, Share, Tags and the action menu on one capsule, and Search,
// which opens into a field. The room between moves the window, and a double click zooms it.
// In a window not in use the name and symbols go grey and the capsules flat, as WaveOS's
// Files has them.
Item {
    id: bar

    required property FileBrowser host
    // Where Back and Forward start.
    property real navX: Look.navGap
    property bool windowActive: Tokens.alwaysActive || Window.active

    function focusSearch() {
        search.forceActiveFocus();
    }

    readonly property color symbolColor: windowActive ? Tokens.colors.labelsVibrantPrimaryAlpha : Look.ink(Look.toolbarInkInactive)
    readonly property real available: width - nav.x - nav.width
    readonly property bool wide: available >= 725
    readonly property bool showField: wide || host.searching
    readonly property var viewSymbols: ["icons", "list", "columns", "gallery"]
    readonly property var titleLook: Tokens.windowLooks.titleBar

    height: Look.toolbarHeight

    WindowMover {
        anchors.fill: parent
    }

    ToolbarCapsule {
        id: nav
        x: bar.navX
        anchors.verticalCenter: parent.verticalCenter

        FilesToolButton {
            Accessible.name: qsTr("Back")
            icon.source: "qrc:/icons/back.svg"
            enabled: bar.host.canGoBack
            onClicked: bar.host.goBack()
        }
        FilesToolButton {
            Accessible.name: qsTr("Forward")
            icon.source: "qrc:/icons/forward.svg"
            enabled: bar.host.canGoForward
            onClicked: bar.host.goForward()
        }
    }
    // The hairline between Back and Forward on their capsule, as Files draws it: the
    // design system's (a divided ToolbarGroup's).
    Rectangle {
        readonly property var look: Tokens.windowLooks.buttonGroups[Look.toolbarSize >= Design.Large ? "xl" : "medium"]

        x: Math.round(nav.x + nav.width / 2 - width / 2)
        anchors.verticalCenter: nav.verticalCenter
        width: look.dividerWidth
        height: look.dividerHeight
        color: {
            const c = Tokens.colors[look.divider[0]];
            return Qt.rgba(c.r, c.g, c.b, c.a * look.divider[1]);
        }
    }

    Image {
        id: folder
        visible: bar.available > 465 && !bar.host.searching
        x: nav.x + nav.width + Look.titleGap
        anchors.verticalCenter: parent.verticalCenter
        width: 16
        height: width
        source: Look.icon("folder")
        sourceSize: Qt.size(32, 32)
        opacity: bar.windowActive ? 1 : 0.5
    }

    // The folder's name: the kit's window title (bold 15), grey in a window not in use.
    Text {
        id: title
        x: folder.x + (folder.visible ? folder.width + 5 : 0)
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(0, trailing.x - x - 12)
        elide: Text.ElideRight
        textFormat: Text.PlainText
        font.pixelSize: bar.titleLook.titleFont.size
        font.weight: bar.titleLook.titleFont.weight
        color: bar.windowActive ? Tokens.colors[bar.titleLook.title[0]] : Look.ink(Look.titleInkInactive)
        text: bar.host.currentUrl.startsWith("filenamesearch:") ? "Searching “" + FileOps.fileName(decodeURIComponent((bar.host.currentUrl.split("url=")[1] || "").split("&")[0])) + "”"
              : bar.host.title
    }

    Row {
        id: trailing
        anchors.right: parent.right
        anchors.rightMargin: Look.toolbarEnd
        anchors.verticalCenter: parent.verticalCenter

        ToolbarCapsule {
            visible: bar.wide
            anchors.verticalCenter: parent.verticalCenter
            Repeater {
                model: bar.viewSymbols
                FilesToolButton {
                    required property int index
                    required property string modelData
                    Accessible.name: [qsTr("Icons"), qsTr("List"), qsTr("Columns"), qsTr("Gallery")][index]
                    icon.source: "qrc:/icons/" + modelData + ".svg"
                    checked: bar.host.viewMode === index
                    onClicked: bar.host.setViewMode(index)
                }
            }
        }

        // Collapse the view group on smaller windows.
        PullDownButton {
            Accessible.name: qsTr("View Options")
            id: viewButton
            visible: !bar.wide
            anchors.verticalCenter: parent.verticalCenter
            width: Look.viewButtonWidth
            toolbar: true
            controlSize: Look.toolbarSize
            icon.source: Look.sym(bar.viewSymbols[bar.host.viewMode] || "icons", bar.symbolColor)
            indicator: Item {
                x: viewButton.width - width - viewButton.toolbarSize.paddingRight
                width: viewButton.indicatorRoom
                height: viewButton.height
                Glyph {
                    anchors.centerIn: parent
                    name: "chevronUpDown"
                    size: Look.toolbarChevronSize
                    weight: viewButton.toolbarSize.indicatorWeight
                    color: bar.symbolColor
                }
            }
            background: CapsuleGlass {
                windowActive: bar.windowActive
                pressedColor: viewButton.look.pressed ? Tokens.colors[viewButton.look.pressed] : "transparent"
                pressedOpacity: viewButton.look.pressedOpacity
            }
            onClicked: viewMenu.popupUnder(viewButton, 0, viewButton.height + 6)
            FilesMenu {
                id: viewMenu
                FilesMenuItem { text: "as Icons"; icon.source: "qrc:/icons/icons.svg"; checkable: true; checked: bar.host.viewMode === 0; shortcut: "⌃1"; onTriggered: bar.host.setViewMode(0) }
                FilesMenuItem { text: "as List"; icon.source: "qrc:/icons/list.svg"; checkable: true; checked: bar.host.viewMode === 1; shortcut: "⌃2"; onTriggered: bar.host.setViewMode(1) }
                FilesMenuItem { text: "as Columns"; icon.source: "qrc:/icons/columns.svg"; checkable: true; checked: bar.host.viewMode === 2; shortcut: "⌃3"; onTriggered: bar.host.setViewMode(2) }
                FilesMenuItem { text: "as Gallery"; icon.source: "qrc:/icons/gallery.svg"; checkable: true; checked: bar.host.viewMode === 3; shortcut: "⌃4"; onTriggered: bar.host.setViewMode(3) }
            }
        }

        Item { width: Look.groupGap; height: 1 }

        // Grouping and sorting (Files's group button).
        PullDownButton {
            Accessible.name: qsTr("Group and Sort")
            id: sortButton
            anchors.verticalCenter: parent.verticalCenter
            width: Look.sortButtonWidth
            toolbar: true
            controlSize: Look.toolbarSize
            icon.source: Look.sym("groupby", bar.symbolColor)
            indicator: Item {
                x: sortButton.width - width - sortButton.toolbarSize.paddingRight
                width: sortButton.indicatorRoom
                height: sortButton.height
                Glyph {
                    anchors.centerIn: parent
                    name: "chevronDown"
                    size: Look.toolbarChevronSize
                    weight: sortButton.toolbarSize.indicatorWeight
                    color: bar.symbolColor
                }
            }
            background: CapsuleGlass {
                windowActive: bar.windowActive
                pressedColor: sortButton.look.pressed ? Tokens.colors[sortButton.look.pressed] : "transparent"
                pressedOpacity: sortButton.look.pressedOpacity
            }
            onClicked: sortMenu.popupUnder(sortButton, 0, sortButton.height + 6)
            // Use Groups, what by while it is on, and Sort By, as Files's group button has
            // them.
            FilesMenu {
                id: sortMenu
                readonly property bool grouping: bar.host.useGroups
                FilesMenuItem { text: "Use Groups"; checkable: true; checked: bar.host.useGroups; shortcut: "⌃⌥0"; onTriggered: bar.host.setUseGroups(!bar.host.useGroups) }
                FilesMenuSeparator {}
                MenuHeader { text: "Group By"; visible: sortMenu.grouping; height: visible ? implicitHeight : 0 }
                FilesMenuItem { shown: sortMenu.grouping; text: "Kind"; checkable: true; checked: bar.host.groupBy === 1; onTriggered: bar.host.setGroupBy(1) }
                FilesMenuItem { shown: sortMenu.grouping; text: "Date Last Opened"; checkable: true; checked: bar.host.groupBy === 2; onTriggered: bar.host.setGroupBy(2) }
                FilesMenuItem { shown: sortMenu.grouping; text: "Date Modified"; checkable: true; checked: bar.host.groupBy === 3; onTriggered: bar.host.setGroupBy(3) }
                FilesMenuItem { shown: sortMenu.grouping; text: "Date Created"; checkable: true; checked: bar.host.groupBy === 4; onTriggered: bar.host.setGroupBy(4) }
                MenuHeader { text: "Sort By" }
                FilesMenuItem { text: "Name"; checkable: true; checked: bar.host.sortColumn === 0; onTriggered: bar.host.sortBy(0) }
                FilesMenuItem { text: "Kind"; checkable: true; checked: bar.host.sortColumn === 3; onTriggered: bar.host.sortBy(3) }
                FilesMenuItem { text: "Date Modified"; checkable: true; checked: bar.host.sortColumn === 1; onTriggered: bar.host.sortBy(1) }
                FilesMenuItem { text: "Size"; checkable: true; checked: bar.host.sortColumn === 2; onTriggered: bar.host.sortBy(2) }
                FilesMenuSeparator {}
                FilesMenuItem { text: "Keep Folders on Top"; checkable: true; checked: bar.host.foldersFirst; onTriggered: bar.host.prefs.foldersFirst = !bar.host.foldersFirst }
                FilesMenuSeparator {}
                FilesMenuItem { text: "Show View Options"; shortcut: "⌃J"; onTriggered: bar.host.toggleViewOptions() }
            }
        }

        Item { width: Look.shareGap; height: 1 }

        ToolbarCapsule {
            anchors.verticalCenter: parent.verticalCenter

            FilesToolButton {
                Accessible.name: qsTr("Share")
                id: shareButton
                icon.source: "qrc:/icons/share.svg"
                enabled: bar.host.selectionCount > 0 || bar.host.folderShareable
                onClicked: shareMenu.popupUnder(shareButton, 0, shareButton.height + 6)

                FilesMenu {
                    id: shareMenu
                    FilesMenuItem { text: "Copy"; onTriggered: FileOps.copyToClipboard(bar.host.shareUrls(), false) }
                    FilesMenuItem { text: "Copy as Pathname"; onTriggered: FileOps.copyPaths(bar.host.shareUrls()) }
                    FilesMenuSeparator {}
                    FilesMenuItem { text: "Open With Other Application…"; onTriggered: FileOps.chooseApp(bar.host.shareUrls()) }
                }
            }
            FilesToolButton {
                Accessible.name: qsTr("Tags")
                id: tagButton
                icon.source: "qrc:/icons/tag.svg"
                enabled: bar.host.selectionCount > 0 && !bar.host.activeModel.isTrash || bar.host.selectionCount === 0 && bar.host.folderShareable
                onClicked: tagMenu.popupUnder(tagButton, 0, tagButton.height + 6)

                TagMenu {
                    id: tagMenu
                    host: bar.host
                }
            }
            FilesToolButton {
                Accessible.name: qsTr("More Actions")
                id: moreButton
                icon.source: "qrc:/icons/more.svg"
                onClicked: bar.host.showActionMenu(moreButton)
            }
        }

        Item { width: Look.searchGap; height: 1 }

        Item {
            anchors.verticalCenter: parent.verticalCenter
            width: bar.showField ? Math.min(Look.searchFieldWidth, Math.max(90, bar.available - 330)) : searchButton.width
            height: searchButton.height

            FilesToolButton {
                Accessible.name: qsTr("Search Files")
                id: searchButton
                visible: !bar.showField
                icon.source: "qrc:/icons/search.svg"
                onClicked: bar.host.openSearch()
            }
            SearchField {
                id: search
                visible: bar.showField
                anchors.fill: parent
                toolbar: true
                controlSize: Look.toolbarSize
                placeholderText: "Search"
                onTextChanged: bar.host.searchText = text
                onAccepted: bar.host.searchDeeper(text)
                onActiveFocusChanged: {
                    if (activeFocus)
                        bar.host.searching = true;
                    else if (text === "" && bar.host.searching && !bar.host.currentUrl.startsWith("filenamesearch:"))
                        bar.host.closeSearch();
                }
                // As Finder: the first Escape empties the field (the folder shows again),
                // a second closes the search field and gives the folder the keys.
                Keys.onEscapePressed: {
                    if (search.text.length > 0) {
                        search.clear();
                        if (bar.host.currentUrl.startsWith("filenamesearch:"))
                            bar.host.closeSearch();
                    } else {
                        bar.host.closeSearch();
                    }
                }
                Connections {
                    target: bar.host
                    function onSearchingChanged() {
                        if (!bar.host.searching)
                            search.clear();
                    }
                }
            }
        }
    }
}
