pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSDiskUtility

// Disk Utility's sidebar: the disks under Internal, External and Disk Images, each with
// its disclosure and its volumes under it, set in by a level (View > Show Only Volumes
// lists only the volumes). The chosen row is an accent pill with its text white, as Disk
// Utility's; a volume not mounted is greyed; an external disk or a disk image has an eject
// button at its end.
SidebarPanel {
    id: sidebar

    required property var host

    showsControls: false

    readonly property var rows: {
        const list = [];
        let section = "";
        for (const item of disks.items) {
            if (host.onlyVolumes && item.kind === "disk") {
                if (item.section !== section) {
                    section = item.section;
                    list.push({ header: section });
                }
                continue;
            }
            if (item.section !== section) {
                section = item.section;
                list.push({ header: section });
            }
            if (item.kind === "volume" && !host.onlyVolumes && host.collapsed[item.parent]) {
                continue;
            }
            list.push(item);
        }
        return list;
    }

    Item {
        width: parent.width
        height: sidebar.height - 2 * sidebar.look.margin - sidebar.look.padding[0]
        readonly property real offset: sidebar.look.margin + sidebar.look.padding[0]

        WindowMover {
            width: parent.width
            height: Look.firstHeaderY - parent.offset
        }

        Flickable {
            y: Look.firstHeaderY - parent.offset
            width: parent.width
            height: parent.height - y
            contentHeight: column.implicitHeight + 10
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: column
                width: parent.width
                Repeater {
                    model: sidebar.rows
                    Loader {
                        id: rowLoader
                        required property var modelData
                        required property int index
                        width: column.width
                        sourceComponent: modelData.header !== undefined ? headerRow : itemRow
                    }
                }
            }
        }
    }

    Component {
        id: headerRow
        SidebarSectionHeader {
            readonly property var entry: parent ? parent.modelData : ({})
            width: parent ? parent.width : 0
            controlSize: Design.sidebarSize
            text: entry.header || ""
            showsDisclosure: false
        }
    }

    Component {
        id: itemRow
        SidebarItem {
            id: row
            readonly property var entry: parent ? parent.modelData : ({})
            readonly property bool chosen: entry.path === sidebar.host.selected
            readonly property bool isDisk: entry.kind === "disk"
            readonly property real setIn: (sidebar.host.onlyVolumes ? 0 : entry.level || 0) * Look.indent

            width: parent ? parent.width : 0
            accentSelection: true
            highlighted: chosen
            opacity: entry.kind === "volume" && !entry.mounted && !chosen ? 0.45 : 1
            text: entry.name || ""
            icon.source: entry.section === "Disk Images" && isDisk ? "qrc:/symbols/diskimage.svg"
                       : entry.section === "External" ? "qrc:/symbols/externaldrive.svg" : "qrc:/symbols/internaldrive.svg"
            symbolSize: Look.diskSymbol * (isDisk ? 1 : Look.volumeSymbol)
            // Disk Utility sets its rows in by less than the kit's folders, with the
            // disclosure nearer the pill's edge and the name further from the symbol.
            leftPadding: Look.iconX - sidebar.look.margin + setIn - look.iconSize / 2
            spacing: Look.textX - Look.iconX - look.iconSize / 2
            rightPadding: look.inset + look.padding[1] + (eject.visible ? eject.width + 2 : 0)
            onClicked: sidebar.host.selected = entry.path

            // The disclosure of a disk.
            indicator: SidebarDisclosure {
                x: Look.disclosureX - sidebar.look.margin + row.setIn - width / 2
                anchors.verticalCenter: parent.verticalCenter
                visible: row.isDisk && !sidebar.host.onlyVolumes
                controlSize: row.controlSize
                dark: row.dark
                color: row.accented ? row.colors.labelsWhite : row.colors.labelsTertiary
                expanded: !sidebar.host.collapsed[row.entry.path]
                toggles: false
                onClicked: {
                    const c = Object.assign({}, sidebar.host.collapsed);
                    c[row.entry.path] = !c[row.entry.path];
                    sidebar.host.collapsed = c;
                }
            }

            T.AbstractButton {
                id: eject
                anchors.right: parent.right
                anchors.rightMargin: Look.ejectInset
                anchors.verticalCenter: parent.verticalCenter
                width: 16
                height: 16
                visible: row.entry.ejectable === true
                onClicked: disks.eject(row.entry.path)
                contentItem: SymbolIcon {
                    source: "qrc:/symbols/eject.svg"
                    size: 11
                    color: row.accented ? row.colors.labelsWhite : row.colors.labelsTertiary
                }
            }
        }
    }
}
