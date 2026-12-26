pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSReminders

// Reminders' sidebar: the smart lists as tiles in two columns (Today, Scheduled, All,
// Flagged, Completed), then the user's lists under My Lists (by account where there is
// more than one), each with how many reminders are left. Add List is at the top, beside the
// sidebar button.
SidebarPanel {
    id: sidebar

    required property var host
    required property PimSources lists

    showsControls: false

    readonly property var tiles: [
        { name: "today", label: "Today", symbol: "today" },
        { name: "scheduled", label: "Scheduled", symbol: "calendar" },
        { name: "all", label: "All", symbol: "tray" },
        { name: "flagged", label: "Flagged", symbol: "flag" },
        { name: "completed", label: "Completed", symbol: "check" }
    ]
    readonly property bool manyAccounts: lists.accounts.length > 1

    Item {
        width: parent.width
        height: sidebar.height - 2 * sidebar.look.margin - sidebar.look.padding[0] - sidebar.look.padding[2]

        WindowMover {
            width: parent.width
            height: Look.listTop
        }

        Flickable {
            id: flick
            y: Look.listTop
            width: parent.width
            height: parent.height - y
            clip: true
            contentHeight: column.height + 8
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: column
                width: parent.width

                Grid {
                    x: Look.tilesX
                    columns: 2
                    columnSpacing: Look.tileGap
                    rowSpacing: Look.tilePitch - Look.tileHeight
                    topPadding: Math.max(0, Look.tilesTop - 18 - Look.listTop)
                    Repeater {
                        model: sidebar.tiles
                        SmartTile {
                            required property var modelData
                            symbol: modelData.symbol
                            label: modelData.label
                            mark: modelData.name === "today" ? String(new Date(sidebar.host.todayEnd.getTime() - 1).getDate()) : ""
                            color: Look.tiles[modelData.name][0]
                            foot: Look.tiles[modelData.name][1]
                            count: sidebar.host.count(modelData.name)
                            showCount: modelData.name !== "completed"
                            current: sidebar.host.current === modelData.name && !sidebar.host.searching
                            onChosen: sidebar.host.choose(modelData.name)
                        }
                    }
                }

                Repeater {
                    model: sidebar.lists.accounts
                    Column {
                        id: group
                        required property var modelData
                        required property int index
                        width: column.width
                        SidebarSectionHeader {
                            width: parent.width
                            height: group.index === 0 ? Look.headerHeight : Look.laterHeaderHeight
                            leftPadding: Look.headerX
                            bottomPadding: Look.headerFoot
                            topPadding: height - bottomPadding - look.titleFont.lineHeight
                            text: sidebar.manyAccounts ? group.modelData.name : "My Lists"
                            faint: true
                            showsDisclosure: false
                        }
                        Repeater {
                            model: sidebar.lists.sources.filter(s => s.accountUid === group.modelData.uid)
                            ListRow {
                                required property var modelData
                                width: group.width
                                entry: modelData
                                count: sidebar.host.listCount(modelData.uid)
                                highlighted: sidebar.host.current === modelData.uid && !sidebar.host.searching
                                onPicked: sidebar.host.choose(modelData.uid)
                                onMenuWanted: item => listMenu.show(modelData, item)
                            }
                        }
                    }
                }
            }
        }

        // Add List, at the top.
        GlassButton {
            id: addList
            x: Look.addListCentre - sidebar.look.margin - width / 2
            y: Look.addListY - sidebar.look.margin - sidebar.look.padding[0] - height / 2
            style: GlassButton.Flat
            symbolSize: Look.addListSymbol
            symbol: Look.sym("add-list")
            onClicked: sidebar.host.listSheet.create()
            ToolTip {
                visible: addList.hovered
                text: "Add List"
            }
        }
    }

    Menu {
        id: listMenu
        property var entry: null
        popupType: T.Popup.Window
        function show(entry, item) {
            listMenu.entry = entry;
            popup(item, 40, item.height);
        }
        MenuItem {
            text: "Show List Info…"
            enabled: listMenu.entry !== null && !listMenu.entry.readOnly
            onTriggered: sidebar.host.listSheet.edit(listMenu.entry)
        }
        MenuSeparator {}
        MenuItem {
            text: "Delete"
            enabled: listMenu.entry !== null && listMenu.entry.removable
            onTriggered: sidebar.host.listSheet.confirmDelete(listMenu.entry)
        }
    }
}
