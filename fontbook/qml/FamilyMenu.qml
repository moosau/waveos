pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design
import WaveOSFontBook

// What can be done with a family, from its tile or row: open it, add it to a collection
// (or take it out of the one shown), validate it, show its file in Files, and remove it
// when it is one the user installed.
Menu {
    id: menu

    required property var host
    property var family: null

    readonly property string name: family ? family.family : ""
    readonly property string inCollection: host.currentSection.indexOf("collection:") === 0 ? host.currentSection.slice(11) : ""

    MenuItem {
        text: "Open"
        onTriggered: menu.host.openFamily(menu.name)
    }
    MenuSeparator {}
    Menu {
        id: collectionsMenu
        title: "Add to Collection"
        Instantiator {
            model: menu.host.collections
            delegate: MenuItem {
                required property var modelData
                text: modelData.name
                enabled: modelData.families.indexOf(menu.name) < 0
                onTriggered: menu.host.addToCollection(modelData.name, menu.name)
            }
            onObjectAdded: (index, object) => collectionsMenu.insertItem(index, object)
            onObjectRemoved: (index, object) => collectionsMenu.removeItem(object)
        }
        MenuSeparator {}
        MenuItem {
            text: "New Collection with “" + menu.name + "”"
            onTriggered: menu.host.newCollection([menu.name])
        }
    }
    MenuItem {
        visible: menu.inCollection !== ""
        height: visible ? implicitHeight : 0
        text: "Remove from “" + menu.inCollection + "”"
        onTriggered: menu.host.removeFromCollection(menu.inCollection, menu.name)
    }
    MenuSeparator {}
    MenuItem {
        text: "Validate Font"
        onTriggered: menu.host.validateFamily(menu.name)
    }
    MenuItem {
        text: "Show in Files"
        enabled: menu.family !== null
        onTriggered: FontLibrary.showInFiles(menu.family.styles[0].file)
    }
    MenuSeparator {}
    MenuItem {
        text: "Remove “" + menu.name + "”…"
        enabled: menu.family !== null && menu.family.anyUser
        onTriggered: menu.host.removeFamily(menu.name)
    }
}
