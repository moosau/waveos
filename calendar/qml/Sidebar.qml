pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSCalendar

// Calendar's sidebar: the calendars, under the name of the account each is in (a CalDAV
// account's name, On My Computer, Subscriptions, Other), each with a checkbox in its
// colour that shows or hides its events; the one chosen is where new events go. The
// holidays are a calendar in Other, as a subscribed holiday calendar, and so are
// the birthdays of the people in Contacts. At the foot, the month, to go to a day.
SidebarPanel {
    id: sidebar

    required property var host
    required property PimSources calendars
    required property var prefs
    required property Holidays holidays

    showsControls: false

    readonly property real glassTop: look.margin + look.padding[0]

    // The sections, in order, each with its calendars; the holidays go in Other.
    readonly property var sections: {
        const result = [];
        for (const account of calendars.accounts) {
            result.push({ uid: account.uid, name: account.name, kind: account.kind,
                          rows: calendars.sources.filter(s => s.accountUid === account.uid) });
        }
        if (holidays.available) {
            const row = { uid: "holidays", name: holidays.name, color: prefs.holidaysColor, selected: prefs.holidaysShown,
                          readOnly: true, removable: false, accountKind: "other", backend: "holidays" };
            let other = result.find(s => s.kind === "other");
            if (!other) {
                other = { uid: "other", name: "Other", kind: "other", rows: [] };
                result.push(other);
            }
            other.rows = other.rows.concat([row]);
        }
        return result;
    }

    function toggle(row) {
        if (row.uid === "holidays")
            prefs.holidaysShown = !prefs.holidaysShown;
        else
            calendars.setSelected(row.uid, !row.selected);
    }

    Item {
        id: body
        width: parent.width
        height: sidebar.height - 2 * sidebar.look.margin - sidebar.look.padding[0] - sidebar.look.padding[2]

        WindowMover {
            width: parent.width
            height: Look.listTop
        }

        Flickable {
            id: list
            y: Look.listTop
            width: parent.width
            height: mini.y - y
            clip: true
            contentHeight: sectionsColumn.height + 12
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: sectionsColumn
                width: parent.width

                Repeater {
                    model: sidebar.sections

                    Column {
                        id: section
                        required property var modelData
                        required property int index
                        width: sectionsColumn.width

                        // The account's name.
                        SidebarSectionHeader {
                            width: parent.width
                            // The first row's middle Look.firstRowCentre under the window's top.
                            height: section.index === 0 ? Math.max(20, Look.firstRowCentre - Look.rowPitch / 2 - (list.y + sidebar.glassTop))
                                                        : Look.sectionGap
                            bottomPadding: Look.headerFoot
                            topPadding: height - bottomPadding - look.titleFont.lineHeight
                            text: section.modelData.name
                            showsDisclosure: false
                            MouseArea {
                                anchors.fill: parent
                                acceptedButtons: Qt.RightButton
                                onClicked: accountMenu.show(section.modelData, this)
                            }
                        }

                        Repeater {
                            model: section.modelData.rows
                            CalendarRow {
                                required property var modelData
                                width: section.width
                                entry: modelData
                                highlighted: sidebar.host.currentCalendar === modelData.uid
                                onShownToggled: sidebar.toggle(modelData)
                                onPicked: sidebar.host.currentCalendar = modelData.readOnly ? "" : modelData.uid
                                onMenuWanted: item => rowMenu.show(modelData, item)
                            }
                        }
                    }
                }
            }
        }

        // The month, under a hairline.
        Rectangle {
            x: Look.miniLineInset
            y: mini.y - 1
            width: parent.width - 2 * Look.miniLineInset
            height: 1
            color: Look.hourLine
        }
        MiniMonth {
            id: mini
            width: parent.width
            height: Look.miniHeight - sidebar.look.margin
            y: parent.height - height
            host: sidebar.host
        }
    }

    // A calendar's menu: its colour, its name, Delete.
    Menu {
        id: rowMenu
        property var row: null
        popupType: T.Popup.Window
        function show(row, item) {
            rowMenu.row = row;
            popup(item, 40, item.height);
        }
        MenuItem {
            text: "Rename…"
            enabled: rowMenu.row !== null && rowMenu.row.uid !== "holidays"
            onTriggered: sidebar.host.calendarSheet.rename(rowMenu.row)
        }
        MenuSeparator {}
        Repeater {
            model: [["Red", 0], ["Orange", 1], ["Yellow", 2], ["Green", 3], ["Blue", 4], ["Purple", 5], ["Brown", 6]]
            MenuItem {
                required property var modelData
                text: modelData[0]
                checkable: true
                checked: rowMenu.row !== null && (rowMenu.row.color || "").toLowerCase() === sidebar.calendars.palette()[modelData[1]]
                onTriggered: {
                    const color = sidebar.calendars.palette()[modelData[1]];
                    if (rowMenu.row.uid === "holidays")
                        sidebar.prefs.holidaysColor = color;
                    else
                        sidebar.calendars.setColor(rowMenu.row.uid, color);
                }
            }
        }
        MenuSeparator {}
        MenuItem {
            text: "Export…"
            enabled: rowMenu.row !== null && rowMenu.row.uid !== "holidays"
            onTriggered: sidebar.host.calendarSheet.exportCalendar(rowMenu.row)
        }
        MenuItem {
            text: "Delete"
            enabled: rowMenu.row !== null && rowMenu.row.removable
            onTriggered: sidebar.host.calendarSheet.confirmDelete(rowMenu.row)
        }
    }

    // An account's menu: a new calendar in it; a server's, refreshed or removed.
    Menu {
        id: accountMenu
        property var account: null
        popupType: T.Popup.Window
        function show(account, item) {
            accountMenu.account = account;
            popup(item, 20, item.height);
        }
        MenuItem {
            text: "New Calendar"
            enabled: accountMenu.account !== null && (accountMenu.account.kind === "local" || accountMenu.account.kind === "remote")
            onTriggered: sidebar.host.calendarSheet.create(accountMenu.account.kind === "remote" ? accountMenu.account.uid : "")
        }
        MenuItem {
            text: "Refresh"
            enabled: accountMenu.account !== null && accountMenu.account.kind === "remote"
            onTriggered: sidebar.host.refreshAll()
        }
        MenuSeparator {}
        MenuItem {
            text: "Remove Account…"
            enabled: accountMenu.account !== null && accountMenu.account.kind === "remote"
            onTriggered: sidebar.host.calendarSheet.confirmRemoveAccount(accountMenu.account)
        }
    }
}
