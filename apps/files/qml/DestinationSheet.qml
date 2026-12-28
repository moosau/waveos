pragma ComponentBehavior: Bound
import QtCore
import QtQuick
import Qt.labs.folderlistmodel
import WaveOS.Design
import WaveOSFiles

Sheet {
    id: sheet
    required property string baseUrl
    signal navigate(string url)
    property bool connecting: false
    property var favorites: []
    readonly property string typed: field.text.trim()
    readonly property int slash: typed.lastIndexOf("/") + 1
    readonly property string prefix: typed.slice(slash)
    readonly property string directory: typed === "~" ? "~" : typed.slice(0, slash) || "."
    readonly property string parentUrl: FileOps.resolve(directory, baseUrl)
    // Only plain server addresses can be saved. Never store credentials or queries.
    readonly property bool canSave: /^(smb|sftp|ftp|dav|davs|nfs):\/\/[a-z0-9._-]+(:\d+)?(\/[^@?#\\\s]*)?$/i.test(typed)
    readonly property int selected: favorites.indexOf(typed)
    width: Look.sheetWidth

    Settings { id: servers; category: "Servers" }
    function show(server) {
        connecting = server;
        servers.sync();
        try {
            const saved = JSON.parse(servers.value("favorites", "[]"));
            favorites = Array.isArray(saved) ? saved.filter(address => typeof address === "string") : [];
        } catch (error) {
            favorites = [];
        }
        field.text = server ? "smb://" : "";
        open();
    }
    function save(list) {
        favorites = list;
        servers.setValue("favorites", JSON.stringify(list));
        servers.sync();
    }
    function visit(url) {
        if (!url)
            return;
        close();
        navigate(url);
    }
    function choose(index) {
        if (index < 0 || index >= results.count)
            return;
        if (connecting) {
            field.text = favorites[index];
            field.forceActiveFocus();
        } else {
            visit(matches[index]);
        }
    }
    onOpened: {
        results.cursor = -1;
        field.forceActiveFocus();
    }
    FolderListModel {
        id: folders
        folder: !sheet.connecting && sheet.visible && sheet.parentUrl.startsWith("file:")
                ? sheet.parentUrl : ""
        showFiles: false
        showHidden: sheet.prefix.startsWith(".")
    }
    // FolderListModel's wildcard filters can leave directories unfiltered.
    readonly property var matches: {
        const paths = [];
        if (connecting || !visible || !parentUrl.startsWith("file:") || folders.status !== FolderListModel.Ready)
            return paths;
        const start = prefix.toLocaleLowerCase();
        for (let i = 0; i < folders.count && paths.length < 50; ++i) {
            if (folders.get(i, "fileName").toLocaleLowerCase().startsWith(start))
                paths.push(folders.get(i, "fileUrl").toString());
        }
        return paths;
    }
    Column {
        width: parent.width
        spacing: Tokens.sheetLooks.spacing
        Text {
            text: sheet.connecting ? qsTr("Connect to Server") : qsTr("Go to Folder")
            font.pixelSize: WindowMetrics.body
            font.weight: Font.Bold
            color: Tokens.colors.labelsPrimary
        }
        TextField {
            id: field
            width: parent.width
            placeholderText: sheet.connecting ? "smb://server/share, sftp://user@host" : "~/Documents, /usr/share"
            Accessible.name: sheet.connecting ? qsTr("Server address") : qsTr("Folder path")
            onTextEdited: results.cursor = -1
            Keys.onDownPressed: if (results.count) results.cursor = (results.cursor + 1) % results.count
            Keys.onUpPressed: if (results.count) results.cursor = results.cursor <= 0 ? results.count - 1 : results.cursor - 1
            onAccepted: {
                if (results.cursor >= 0 && (!sheet.connecting || sheet.selected !== results.cursor))
                    sheet.choose(results.cursor);
                else if (go.enabled)
                    go.clicked();
            }
        }
        Text {
            text: sheet.connecting ? qsTr("Favorite Servers") : qsTr("Go to")
            font.pixelSize: WindowMetrics.body
            color: Tokens.colors.labelsSecondary
            visible: sheet.connecting || results.count > 0
        }
        ListView {
            id: results
            width: parent.width
            height: sheet.connecting ? 120 : Math.min(5, count) * 30
            visible: height > 0
            clip: true
            model: sheet.connecting ? sheet.favorites : sheet.matches
            property int cursor: -1
            onModelChanged: cursor = -1
            onCursorChanged: if (cursor >= 0) positionViewAtIndex(cursor, ListView.Contain)
            delegate: SidebarItem {
                id: row
                required property int index
                required property string modelData
                width: results.width
                height: 30
                text: sheet.connecting ? modelData : FileOps.displayPath(modelData)
                highlighted: results.cursor === index || (sheet.connecting && sheet.selected === index)
                onClicked: sheet.choose(index)
            }
        }
        Item {
            width: parent.width
            height: actions.height
            Row {
                visible: sheet.connecting
                spacing: 4
                PushButton {
                    text: "+"
                    Accessible.name: qsTr("Add favorite server")
                    enabled: sheet.canSave && sheet.selected < 0
                    onClicked: sheet.save(sheet.favorites.concat([sheet.typed]))
                }
                PushButton {
                    text: "−"
                    Accessible.name: qsTr("Remove favorite server")
                    enabled: sheet.selected >= 0
                    onClicked: sheet.save(sheet.favorites.filter(url => url !== sheet.typed))
                }
                PushButton {
                    text: qsTr("Browse")
                    onClicked: sheet.visit("remote:/")
                }
            }
            Row {
                id: actions
                anchors.right: parent.right
                spacing: 8
                PushButton {
                    text: qsTr("Cancel")
                    onClicked: sheet.close()
                }
                PushButton {
                    id: go
                    text: sheet.connecting ? qsTr("Connect") : qsTr("Go")
                    style: PushButton.Preferred
                    enabled: sheet.typed.length > 0 && sheet.typed !== "smb://"
                    onClicked: sheet.visit(FileOps.resolve(sheet.typed, sheet.baseUrl))
                }
            }
        }
    }
}
