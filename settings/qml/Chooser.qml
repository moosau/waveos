import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSSettings

// A list to pick one thing from, in the design system's Sheet over the window: a search
// field at the top, the list under it (the kit's list rows, a second column for what more
// there is to say), and Cancel. Used to add an app, a keyboard layout, a printer.
Sheet {
    id: chooser

    property string title: ""
    // [{name, detail, icon, value}]
    property var items: []
    property string hint: "Search"
    property string emptyText: "Nothing found."
    signal chosen(var value)

    readonly property var shown: {
        const words = search.text.trim().toLowerCase();
        if (words.length === 0)
            return items;
        return items.filter(item => String(item.name).toLowerCase().indexOf(words) >= 0
            || String(item.detail || "").toLowerCase().indexOf(words) >= 0);
    }

    function pick(value) {
        // Closed first: what is chosen can change the list, and the row with it, before a
        // later line would run.
        chooser.close();
        chooser.chosen(value);
    }

    parent: T.Overlay.overlay
    width: Look.chooserWidth
    height: Look.chooserHeight
    onOpened: {
        search.clear();
        search.forceActiveFocus();
        list.positionViewAtBeginning();
    }

    contentItem: Column {
        spacing: Tokens.sheetLooks.spacing / 2

        Text {
            width: parent.width
            text: chooser.title
            color: Tokens.colors.labelsPrimary
            font: Tokens.headlineRegular
            elide: Text.ElideRight
        }
        SearchField {
            id: search
            width: parent.width
            placeholderText: chooser.hint
            // As macOS: Escape empties the field first, then leaves it.
            Keys.onEscapePressed: if (!search.clearFirst()) search.focus = false
            onAccepted: {
                if (chooser.shown.length > 0)
                    chooser.pick(chooser.shown[0].value);
            }
        }
        GroupBox {
            width: parent.width
            height: parent.height - y - cancel.height - parent.spacing
            padding: 0
            topPadding: Tokens.formLooks.groupPadding[3] / 2
            bottomPadding: Tokens.formLooks.groupPadding[3] / 2

            ListView {
                id: list
                anchors.fill: parent
                clip: true
                model: chooser.shown
                boundsBehavior: Flickable.StopAtBounds
                T.ScrollBar.vertical: ScrollBar {}

                delegate: ListItem {
                    required property var modelData
                    width: ListView.view.width
                    text: modelData.name
                    icon.source: Look.icon(modelData.icon)
                    columns: modelData.detail ? [modelData.detail] : []
                    // Of the list's width, not the row's own: a row not given its width yet is as
                    // wide as its columns.
                    columnWidths: modelData.detail ? [Math.round(ListView.view.width * 0.45)] : []
                    onClicked: chooser.pick(modelData.value)
                }

                Text {
                    anchors.centerIn: parent
                    visible: list.count === 0
                    text: chooser.emptyText
                    color: Tokens.colors.labelsSecondary
                    font: Tokens.bodyRegular
                }
            }
        }
        PushButton {
            id: cancel
            anchors.right: parent.right
            text: "Cancel"
            onClicked: chooser.close()
        }
    }
}
