pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design
import WaveOSFiles

// Get Info: a window of its own for the item, titled "<name> Info", as WaveOS has it. At its top the item's icon, its name and size, and when it
// was changed; under that the sections, each opened and closed with its chevron and
// ruled off from the next: General (its kind, size (a folder's measured, all that is in
// it), where it is, when it was made and changed), More Info (when it was last opened),
// Name & Extension (the name, which can be changed there), Open with (the app it opens
// with), Preview, and Sharing & Permissions. It stays open beside Files's windows until
// closed. Tags, comments and the Stationery pad and Locked boxes are left out: WaveOS has
// nothing behind them here.
FilesPanel {
    id: info

    property var item: ({})
    property string measured: ""
    readonly property var apps: item.mimeType && !item.isDir ? FileOps.appsFor(item.mimeType) : []
    readonly property bool renamable: !!item.url && item.url.startsWith("file:") && !item.isFolderShown && item.writable !== false

    // A window of its own, not one held over its Files window.
    transientParent: null
    title: (item.name || "") + " Info"
    titleIcon: item.iconName ? Look.icon(item.iconName, item.isDir) : ""
    width: Look.infoWidth
    height: Math.min(barHeight + bodyHeight, Screen.desktopAvailableHeight - 80)
    minimumWidth: Look.infoWidth
    maximumWidth: Look.infoWidth

    Component.onCompleted: {
        if (item.isDir && item.url) {
            measured = "Calculating…";
            FileOps.measure(item.url);
        }
    }
    Connections {
        target: FileOps
        function onSizeMeasured(url, size, files, folders) {
            if (url === info.item.url)
                info.measured = FileOps.formatSize(size) + " for " + (files + folders) + (files + folders === 1 ? " item" : " items");
        }
        function onRenamed(from, to) {
            if (from === info.item.url) {
                const next = Object.assign({}, info.item);
                next.url = to;
                next.name = FileOps.fileName(to);
                info.item = next;
            }
        }
    }

    // A line of a section: its name ending at the section's column, what it is after it.
    component Line: Item {
        id: line
        property string label
        property string value
        property real column: Look.infoColumn
        width: parent ? parent.width : 0
        height: Math.max(Look.infoRowPitch, valueText.contentHeight + Look.infoRowPitch - Look.infoTextSize - 2)
        Text {
            x: line.column - width
            text: line.label + ":"
            font.pixelSize: Look.infoTextSize
            color: Tokens.colors.labelsPrimary
        }
        Text {
            id: valueText
            x: line.column + Look.infoValueGap
            width: line.width - x - Look.infoPadding
            text: line.value
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            lineHeight: Look.infoRowPitch
            lineHeightMode: Text.FixedHeight
            font.pixelSize: Look.infoTextSize
            color: Tokens.colors.labelsPrimary
        }
    }

    // A section: its chevron and name on a row of its own, ruled off from the one before,
    // and what is in it while open.
    component Section: Column {
        id: section
        property string title
        property bool open: false
        default property alias rows: inner.data
        width: parent ? parent.width : 0

        Rectangle {
            width: section.width
            height: 1
            color: Look.ink(Look.infoRuleInk)
        }
        Item {
            width: section.width
            height: Look.infoSectionHeight
            DisclosureTriangle {
                x: Look.infoChevronCentre - width / 2
                anchors.verticalCenter: parent.verticalCenter
                style: DisclosureTriangle.Chevron
                checked: section.open
                onToggled: section.open = checked
            }
            Text {
                x: Look.infoSectionTitleX
                anchors.verticalCenter: parent.verticalCenter
                text: section.title + ":"
                font.pixelSize: Look.infoTextSize
                color: Tokens.colors.labelsPrimary
            }
            TapHandler {
                onTapped: section.open = !section.open
            }
        }
        Column {
            id: inner
            visible: section.open
            width: section.width
            topPadding: Look.infoSectionTop
            bottomPadding: Look.infoSectionBottom
        }
    }

    Column {
        width: parent.width

        // The item: its icon, name and size, and when it was changed.
        Item {
            width: parent.width
            height: Look.infoHeaderHeight
            Image {
                x: Look.infoIconX
                y: Look.infoIconY
                width: 32
                height: 32
                source: info.item.thumbnail || Look.icon(info.item.iconName, info.item.isDir)
                sourceSize: Qt.size(64, 64)
                fillMode: Image.PreserveAspectFit
            }
            Text {
                id: nameText
                x: Look.infoNameX
                y: Look.infoNameBaseline - baselineOffset
                width: sizeText.x - x - 8
                text: info.item.name || ""
                textFormat: Text.PlainText
                elide: Text.ElideMiddle
                font.pixelSize: WindowMetrics.body
                font.weight: Font.Bold
                color: Tokens.colors.labelsPrimary
            }
            Text {
                id: sizeText
                x: parent.width - Look.infoSizeEnd - width
                y: Look.infoNameBaseline - baselineOffset
                text: info.item.isDir ? (info.measured.startsWith("Calc") ? "" : info.measured.split(" for ")[0]) : (info.item.sizeText || "")
                font.pixelSize: WindowMetrics.body
                color: Tokens.colors.labelsPrimary
            }
            Text {
                x: Look.infoNameX
                y: Look.infoModifiedBaseline - baselineOffset
                width: parent.width - x - Look.infoSizeEnd
                elide: Text.ElideRight
                text: "Modified: " + (info.item.modified || "--")
                font.pixelSize: WindowMetrics.caption
                color: Tokens.colors.labelsSecondary
            }
        }

        Section {
            title: "General"
            open: true
            Line { label: "Kind"; value: info.item.kind || "" }
            Line { label: "Size"; value: info.item.isDir ? info.measured : (info.item.sizeText ? info.item.bytes + " bytes (" + info.item.sizeText + " on disk)" : "") }
            Line { label: "Where"; value: info.item.where || "" }
            Line { label: "Created"; value: info.item.created || "--" }
            Line { label: "Modified"; value: info.item.modified || "--" }
        }

        Section {
            title: "More Info"
            Line { label: "Last opened"; column: Look.infoWideColumn; value: info.item.accessed || "--" }
        }

        Section {
            title: "Name & Extension"
            Item {
                width: parent.width
                height: nameField.height + 6
                TextField {
                    id: nameField
                    x: Look.infoPadding
                    width: parent.width - 2 * Look.infoPadding
                    text: info.item.name || ""
                    enabled: info.renamable
                    onAccepted: if (text.trim() !== "" && text !== info.item.name) FileOps.rename(info.item.url, text)
                }
            }
        }

        Section {
            title: "Open with"
            visible: !info.item.isDir
            Text {
                x: Look.infoPadding
                width: parent.width - 2 * Look.infoPadding
                height: Look.infoRowPitch
                text: info.apps.length > 0 ? info.apps[0].name : "No app is set to open this"
                font.pixelSize: Look.infoTextSize
                color: Tokens.colors.labelsPrimary
            }
        }

        Section {
            title: "Preview"
            open: true
            Item {
                width: parent.width
                height: Look.infoPreview + 6
                Rectangle {
                    x: Look.infoPreviewInset
                    width: parent.width - 2 * Look.infoPreviewInset
                    height: Look.infoPreview
                    color: "transparent"
                    border.width: 1
                    border.color: Look.ink(Look.infoRuleInk)
                    Image {
                        anchors.fill: parent
                        anchors.margins: 12
                        source: info.item.thumbnail || Look.icon(info.item.iconName, info.item.isDir)
                        sourceSize: Qt.size(2 * Look.infoPreview, 2 * Look.infoPreview)
                        fillMode: Image.PreserveAspectFit
                    }
                }
            }
        }

        Section {
            title: "Sharing & Permissions"
            Text {
                x: Look.infoPadding
                height: Look.infoRowPitch + 4
                text: info.item.writable === false ? "You can only read" : "You can read and write"
                font.pixelSize: Look.infoTextSize
                color: Tokens.colors.labelsPrimary
            }
            Line { label: "Owner"; column: Look.infoWideColumn; value: info.item.owner || "--" }
            Line { label: "Group"; column: Look.infoWideColumn; value: info.item.group || "--" }
            Line { label: "Permissions"; column: Look.infoWideColumn; value: info.item.permissions || "--" }
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Look.ink(Look.infoRuleInk)
        }
        Item { width: 1; height: 10 }
    }
}
