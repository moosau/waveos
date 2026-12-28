pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design
import WaveOSFiles

// Files's tags for what is selected (or, with nothing selected, the folder shown): each
// colour, checked where the first item has it, turned on or off for them all.
FilesMenu {
    id: menu

    required property FileBrowser host
    property var current: []

    onAboutToShow: {
        const urls = host.shareUrls();
        current = urls.length > 0 ? FileOps.tags(urls[0]) : [];
    }

    MenuHeader { text: "Tags" }
    Instantiator {
        model: Look.tags
        onObjectAdded: (index, object) => menu.insertItem(index + 1, object)
        onObjectRemoved: (index, object) => menu.removeItem(object)
        delegate: FilesMenuItem {
            required property var modelData
            text: modelData.name
            checkable: true
            checked: menu.current.indexOf(modelData.name) >= 0
            onTriggered: FileOps.setTag(menu.host.shareUrls(), modelData.name, menu.current.indexOf(modelData.name) < 0)

            Rectangle {
                x: parent.width - 30
                anchors.verticalCenter: parent.verticalCenter
                width: 10
                height: 10
                radius: 5
                color: Tokens.colors[modelData.color]
            }
        }
    }
}
