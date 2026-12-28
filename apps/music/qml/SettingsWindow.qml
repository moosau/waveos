pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSMusic

// Music > Settings (⌃,): the folders the library is made of (Music, and any added here), and
// whether File > Add to Library copies songs into Music, in a folder for each artist and
// album, or leaves them where they are and takes their folder into the library, as Music's
// "Copy files to Music Media folder when adding to Library".
Window {
    id: settings

    width: 480
    height: 400
    minimumWidth: 420
    minimumHeight: 320
    title: "Music Settings"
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
            text: "Music shows the songs in these folders and the folders inside them."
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
            text: "Copy files to the Music folder when adding to Library"
            checked: library.copyImports
            onToggled: library.copyImports = checked
        }
    }
}
