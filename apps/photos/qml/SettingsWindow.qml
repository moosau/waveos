pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSPhotos

// Photos > Settings (⌃,): the folders the library is made of (Pictures, and any added
// here), and whether File > Import copies what it brings into Pictures or leaves it where it
// is and takes its folder into the library, as Photos' "Copy items to the Photos library".
Window {
    id: settings

    width: 480
    height: 400
    minimumWidth: 420
    minimumHeight: 320
    title: "Photos Settings"
    color: Tokens.colors.windowBackground

    Column {
        anchors.fill: parent
        anchors.margins: 20
        spacing: 14

        Text {
            text: "Library Folders"
            color: Tokens.colors.labelsPrimary
            font.pixelSize: WindowMetrics.body
            font.weight: Font.Bold
        }
        Text {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Photos shows the pictures and videos in these folders and the folders inside them."
            color: Tokens.colors.labelsSecondary
            font.pixelSize: Tokens.calloutRegular.pixelSize
        }
        Rectangle {
            width: parent.width
            height: 160
            radius: 8
            color: Tokens.colors.fillsOpaqueQuinary
            border.width: 1
            border.color: Tokens.colors.labelsQuinary

            ListView {
                id: folderList
                anchors.fill: parent
                anchors.margins: 4
                clip: true
                model: library.folders
                currentIndex: -1
                delegate: ListItem {
                    required property string modelData
                    required property int index
                    width: ListView.view.width
                    text: modelData
                    highlighted: ListView.isCurrentItem
                    onClicked: folderList.currentIndex = index
                }
            }
        }
        Row {
            spacing: 6
            PushButton {
                text: "Add Folder…"
                onClicked: {
                    const folder = library.chooseFolder("Add a Folder to the Library");
                    if (folder !== "")
                        library.addFolder(folder);
                }
            }
            PushButton {
                text: "Remove"
                enabled: folderList.currentIndex >= 0
                onClicked: {
                    library.removeFolder(library.folders[folderList.currentIndex]);
                    folderList.currentIndex = -1;
                }
            }
        }
        Item { width: 1; height: 4 }
        CheckBox {
            text: "Importing: Copy items to the Pictures folder"
            checked: library.copyImports
            onToggled: library.copyImports = checked
        }
        Text {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Items in Recently Deleted are deleted for good after 30 days."
            color: Tokens.colors.labelsSecondary
            font.pixelSize: Tokens.calloutRegular.pixelSize
        }
    }
}
