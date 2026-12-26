pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSContacts

// Contacts' sidebar: All Contacts, then each account under its name (a CardDAV account's,
// On My Computer), with its address books ("All On My Computer" for the one there is) and
// their groups under them. The one chosen is on a grey pill, its name in the accent.
SidebarPanel {
    id: sidebar

    required property var host
    required property PimSources books
    required property var prefs

    showsControls: false

    component Row_: SidebarItem {
        property string scope
        width: parent ? parent.width : 0
        implicitHeight: Look.rowHeight
        faintSelection: true
        labelInset: Look.textX + level * 14
        highlighted: sidebar.prefs.scope === scope
        onPicked: sidebar.prefs.scope = scope
    }

    Item {
        width: parent.width
        height: sidebar.height - 2 * sidebar.look.margin - sidebar.look.padding[0] - sidebar.look.padding[2]

        WindowMover {
            width: parent.width
            height: Look.listTopInGlass
        }

        Flickable {
            y: Look.listTopInGlass
            width: parent.width
            height: parent.height - y
            clip: true
            contentHeight: column.height + 12
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: column
                width: parent.width

                Row_ {
                    text: "All Contacts"
                    scope: "all"
                }

                Repeater {
                    model: sidebar.books.accounts
                    Column {
                        id: account
                        required property var modelData
                        width: column.width
                        readonly property var mine: sidebar.books.sources.filter(s => s.accountUid === modelData.uid)
                        SidebarSectionHeader {
                            width: parent.width
                            height: Look.headerHeight
                            bottomPadding: Look.headerFoot
                            topPadding: height - bottomPadding - look.titleFont.lineHeight
                            text: account.modelData.name
                            showsDisclosure: false
                            MouseArea {
                                anchors.fill: parent
                                acceptedButtons: Qt.RightButton
                                onClicked: accountMenu.show(account.modelData, account)
                            }
                        }
                        Repeater {
                            model: account.mine
                            Column {
                                id: book
                                required property var modelData
                                width: account.width
                                Row_ {
                                    text: account.mine.length === 1 ? "All " + account.modelData.name : book.modelData.name
                                    scope: "book:" + book.modelData.uid
                                    onMenuWanted: item => bookMenu.show(book.modelData, item)
                                }
                                Repeater {
                                    model: sidebar.host.groupsOf(book.modelData.uid)
                                    Row_ {
                                        required property string modelData
                                        text: modelData
                                        level: 1
                                        scope: "group:|" + book.modelData.uid + "|" + modelData
                                        onMenuWanted: item => groupMenu.show(book.modelData.uid, modelData, item)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Menu {
        id: groupMenu
        property string book
        property string name
        popupType: T.Popup.Window
        function show(book, name, item) {
            groupMenu.book = book;
            groupMenu.name = name;
            popup(item, 40, item.height);
        }
        MenuItem {
            text: "Delete Group"
            onTriggered: {
                // The group goes; the cards in it stay.
                for (const c of sidebar.host.allContacts()) {
                    if (c.source === groupMenu.book && c.groups.indexOf(groupMenu.name) >= 0)
                        sidebar.host.setGroups(c, c.groups.filter(g => g !== groupMenu.name));
                }
                sidebar.prefs.emptyGroups = sidebar.prefs.emptyGroups.filter(e => e !== groupMenu.book + "|" + groupMenu.name);
                sidebar.prefs.scope = "all";
            }
        }
    }
    Menu {
        id: bookMenu
        property var book: null
        popupType: T.Popup.Window
        function show(book, item) {
            bookMenu.book = book;
            popup(item, 40, item.height);
        }
        MenuItem {
            text: "New Group"
            onTriggered: {
                sidebar.prefs.scope = "book:" + bookMenu.book.uid;
                sidebar.host.newGroup();
            }
        }
        MenuItem {
            text: "Export Group…"
            onTriggered: {
                sidebar.prefs.scope = "book:" + bookMenu.book.uid;
                sidebar.host.exportShown();
            }
        }
    }
    Menu {
        id: accountMenu
        property var account: null
        popupType: T.Popup.Window
        function show(account, item) {
            accountMenu.account = account;
            popup(item, 20, item.height);
        }
        MenuItem {
            text: "Refresh"
            enabled: accountMenu.account !== null && accountMenu.account.kind === "remote"
            onTriggered: sidebar.host.refreshAll()
        }
        MenuItem {
            text: "Remove Account"
            enabled: accountMenu.account !== null && accountMenu.account.kind === "remote"
            onTriggered: sidebar.books.removeAccount(accountMenu.account.uid)
        }
    }
}
