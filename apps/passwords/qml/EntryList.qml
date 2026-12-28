pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSPasswords

// The middle column: the category's name with its count under it, Sort and Add on one
// capsule of glass at the right, and the entries (or Wi-Fi networks) under them, the chosen
// one on the accent. The arrow keys move through them; Delete deletes the one chosen.
Item {
    id: column

    required property var host
    required property var prefs

    readonly property var items: host.shown

    WindowTitle {
        x: Look.titleX
        y: Look.titleCentre - height / 2
        width: Math.max(0, bar.x - x - 8)
        text: column.host.categoryNames[column.host.category]
        subtitle: column.items.length === 1 ? "1 Item" : column.items.length + " Items"
    }

    ToolbarGroup {
        id: bar
        controlSize: Design.Large
        anchors.right: parent.right
        anchors.rightMargin: Look.barEnd
        y: Look.barTop

        ToolbarButton {
            Accessible.name: qsTr("Sort Passwords")
            id: sortButton
            controlSize: Design.Large
            icon.source: Look.sym("sort")
            enabled: column.host.category !== "wifi"
            onClicked: sortMenu.popup(sortButton, 0, sortButton.height + 6)
        }
        ToolbarButton {
            Accessible.name: qsTr("New Password")
            controlSize: Design.Large
            icon.source: Look.sym("plus")
            onClicked: column.host.addEntry()
        }
    }

    // Sort By: the field, then the order.
    Menu {
        id: sortMenu
        popupType: T.Popup.Window

        MenuHeader { text: "Sort By" }
        Repeater {
            model: [["title", "Title"], ["website", "Website"], ["created", "Date Created"], ["modified", "Date Edited"]]
            delegate: MenuItem {
                required property var modelData
                text: modelData[1]
                checkable: true
                checked: column.prefs.sortBy === modelData[0]
                onTriggered: column.prefs.sortBy = modelData[0]
            }
        }
        MenuSeparator {}
        MenuItem {
            text: column.prefs.sortBy === "created" || column.prefs.sortBy === "modified" ? "Oldest First" : "Ascending"
            checkable: true
            checked: column.prefs.ascending
            onTriggered: column.prefs.ascending = true
        }
        MenuItem {
            text: column.prefs.sortBy === "created" || column.prefs.sortBy === "modified" ? "Newest First" : "Descending"
            checkable: true
            checked: !column.prefs.ascending
            onTriggered: column.prefs.ascending = false
        }
    }

    ListView {
        id: view
        y: Look.rowsTop
        width: parent.width
        height: parent.height - y
        clip: true
        model: column.items
        spacing: 0
        bottomMargin: 10
        boundsBehavior: Flickable.StopAtBounds
        keyNavigationEnabled: false
        focus: true
        T.ScrollBar.vertical: ScrollBar {}

        delegate: EntryRow {
            required property var modelData
            width: view.width
            entry: modelData
            wifi: column.host.category === "wifi"
            chosen: modelData.path === column.host.chosen
            onClicked: {
                column.host.editing = false;
                column.host.chosen = modelData.path;
                view.forceActiveFocus();
            }
            onDoubleClicked: column.host.editEntry()
        }

        function step(by) {
            const list = column.items;
            let at = list.findIndex(e => e.path === column.host.chosen);
            at = Math.max(0, Math.min(list.length - 1, at + by));
            if (list.length > 0) {
                column.host.editing = false;
                column.host.chosen = list[at].path;
                view.positionViewAtIndex(at, ListView.Contain);
            }
        }
        Keys.onUpPressed: step(-1)
        Keys.onDownPressed: step(1)
        // The forward-delete key is on Backspace's key.
        Keys.onDeletePressed: column.host.deleteEntry()
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Backspace) {
                column.host.deleteEntry();
                event.accepted = true;
            }
        }
        Keys.onReturnPressed: column.host.editEntry()

        // Nothing to list: what the category would hold.
        Text {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -40
            width: parent.width - 40
            visible: column.items.length === 0
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            color: Tokens.colors.labelsSecondary
            font.pixelSize: WindowMetrics.body
            text: column.host.searchText !== "" ? "No Results"
                : column.host.category === "codes" ? "No Codes"
                : column.host.category === "wifi" ? "No Wi-Fi Networks"
                : column.host.category === "security" ? "No Security Recommendations"
                : column.host.category === "deleted" ? "No Deleted Passwords"
                : "No Passwords"
        }
    }
}
