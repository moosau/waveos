pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSFontBook

// Font Book's sidebar: Fonts (All Fonts, My Fonts), Languages (the
// system's), Collections (the user's, which can be renamed, deleted and added to) and Smart
// Collections (Fixed Width). The chosen row is filled with the accent, as Font Book's is.
// The traffic lights are the window's, laid over the panel's top, with the sidebar button.
SidebarPanel {
    id: sidebar

    required property var host

    showsControls: false

    // Starts renaming a collection, in place.
    function rename(name) {
        renaming = name;
    }
    property string renaming: ""

    Item {
        width: parent.width
        height: Look.sidebarTop
        WindowMover {
            anchors.fill: parent
        }
        // On the toolbar's line: its middle 25.75 down from the window's top, 28 square,
        // its symbol 19.5 across on the glass.
        T.AbstractButton {
            id: hide
            anchors.right: parent.right
            anchors.rightMargin: 9
            y: Look.controlsCentre - sidebar.look.margin - sidebar.look.padding[0] - height / 2
            width: 28
            height: 28
            focusPolicy: Qt.NoFocus
            onClicked: sidebar.host.toggleSidebar()
            background: Rectangle {
                radius: 6
                color: hide.down ? Qt.rgba(Tokens.colors.controlFill.r, Tokens.colors.controlFill.g, Tokens.colors.controlFill.b, 0.1) : "transparent"
            }
            contentItem: Item {
                SymbolIcon {
                    anchors.centerIn: parent
                    size: 22
                    source: Look.sym("sidebar")
                    color: Tokens.colors.labelsPrimary
                    opacity: hide.down ? 0.45 : 0.78
                }
            }
        }
    }

    Flickable {
        width: parent.width
        height: sidebar.height - 2 * sidebar.look.margin - sidebar.look.padding[0] - Look.sidebarTop
        contentHeight: rows.implicitHeight + 12
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        T.ScrollBar.vertical: ScrollBar {}

        Column {
            id: rows
            width: parent.width

            SidebarSectionHeader { text: "Fonts"; width: parent.width; showsDisclosure: false }
            Row_ { section: "all"; text: "All Fonts"; icon.source: Look.sym("allfonts") }
            Row_ { section: "mine"; text: "My Fonts"; icon.source: Look.sym("myfonts") }

            SidebarSectionHeader { text: "Languages"; width: parent.width; showsDisclosure: false }
            Row_ { section: "language"; text: FontLibrary.languageName; icon.source: Look.sym("language") }

            SidebarSectionHeader {
                id: collectionsHeader
                text: "Collections"
                width: parent.width
            }
            Repeater {
                model: collectionsHeader.expanded ? sidebar.host.collections : []
                Item {
                    id: collectionRow
                    required property var modelData
                    width: rows.width
                    height: item.height
                    Row_ {
                        id: item
                        width: parent.width
                        section: "collection:" + collectionRow.modelData.name
                        text: sidebar.renaming === collectionRow.modelData.name ? "" : collectionRow.modelData.name
                        icon.source: Look.sym("collection")
                        onRightClicked: {
                            collectionMenu.name = collectionRow.modelData.name;
                            collectionMenu.popup();
                        }
                        onDoubleClicked: sidebar.rename(collectionRow.modelData.name)
                    }
                    TextField {
                        visible: sidebar.renaming === collectionRow.modelData.name
                        // Where the row's name is (Files's name column, 46 in).
                        x: 46
                        width: parent.width - x - 14
                        anchors.verticalCenter: parent.verticalCenter
                        controlSize: Design.Small
                        text: collectionRow.modelData.name
                        onVisibleChanged: if (visible) { forceActiveFocus(); selectAll(); }
                        onAccepted: {
                            sidebar.host.renameCollection(collectionRow.modelData.name, text);
                            sidebar.renaming = "";
                        }
                        onActiveFocusChanged: if (!activeFocus && visible) {
                            sidebar.host.renameCollection(collectionRow.modelData.name, text);
                            sidebar.renaming = "";
                        }
                        Keys.onEscapePressed: sidebar.renaming = ""
                    }
                }
            }

            SidebarSectionHeader {
                id: smartHeader
                text: "Smart Collections"
                width: parent.width
            }
            Row_ {
                visible: smartHeader.expanded
                height: visible ? implicitHeight : 0
                section: "smart:mono"
                text: "Fixed Width"
                icon.source: Look.sym("smart")
            }
        }
    }

    component Row_: SidebarItem {
        id: row
        required property string section
        signal rightClicked()
        width: rows.width
        accentSelection: true
        highlighted: sidebar.host.currentSection === section
        onClicked: sidebar.host.setSection(section)
        TapHandler {
            acceptedButtons: Qt.RightButton
            onTapped: row.rightClicked()
        }
    }

    Menu {
        id: collectionMenu
        property string name
        MenuItem { text: "Rename Collection"; onTriggered: sidebar.rename(collectionMenu.name) }
        MenuItem { text: "Delete Collection"; onTriggered: sidebar.host.deleteCollection(collectionMenu.name) }
        MenuSeparator {}
        MenuItem { text: "New Collection"; onTriggered: sidebar.host.newCollection([]) }
    }
}
