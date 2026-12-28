pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design
import WaveOSFiles

// Files supplies the destination and drop handling. The kit lays out the row.
SidebarItem {
    id: row

    required property string location
    property string label: ""
    property string url: ""
    property string symbol: ""
    // A tag's colour (a palette name), drawn as a dot where the symbol would be.
    property string tagColor: ""
    property bool ejectable: false
    property bool acceptsDrops: url.startsWith("file:") || url.startsWith("trash:")

    signal ejectClicked()

    readonly property bool current: location.replace(/\/$/, "") === url.replace(/\/$/, "")
    text: label
    highlighted: current || drop.containsDrag
    height: kitSize === "medium" ? Look.sidebarRowHeight : look.height
    leadCentre: Look.sidebarSymbolX + Look.sidebarSymbolSize / 2
    labelInset: Look.sidebarTextX + (symbolSize - Look.sidebarSymbolSize) / 2
    rightPadding: look.inset + (ejectable ? 28 : look.padding[1])
    symbolSize: kitSize === "medium" ? Look.sidebarSymbolSize : look.iconSize
    leading: placeIcon

    Component {
        id: placeIcon
        Item {
            width: row.symbolSize
            height: width
            Image {
                anchors.fill: parent
                sourceSize: Qt.size(width * 2, height * 2)
                source: row.symbol ? Look.sym(row.symbol, row.windowActive ? row.colors.accentLabel : row.symbolColor) : ""
            }
            Rectangle {
                visible: row.tagColor !== ""
                anchors.centerIn: parent
                width: 11
                height: width
                radius: width / 2
                color: row.tagColor ? row.colors[row.tagColor] : "transparent"
            }
        }
    }

    // Eject, at the end of a disk's row.
    ActionArea {
        label: qsTr("Eject %1").arg(row.label)
        anchors.fill: undefined
        visible: row.ejectable
        Accessible.ignored: !row.ejectable
        anchors.right: parent.right
        anchors.rightMargin: row.look.inset + 6
        anchors.verticalCenter: parent.verticalCenter
        width: 18
        height: 18
        onClicked: row.ejectClicked()

        Image {
            anchors.centerIn: parent
            width: 14
            height: 14
            sourceSize: Qt.size(28, 28)
            source: Look.sym("eject", Tokens.colors.labelsSecondary)
        }
    }

    DropArea {
        id: drop
        anchors.fill: parent
        enabled: row.acceptsDrops
        onEntered: (drag) => {
            if (!drag.hasUrls)
                drag.accepted = false;
        }
        onDropped: (drop) => {
            const urls = drop.urls.map(u => u.toString());
            FileOps.drop(urls, row.url, drop.proposedAction === Qt.LinkAction ? 3 : 0);
            drop.accept(Qt.CopyAction);
        }
    }
}
