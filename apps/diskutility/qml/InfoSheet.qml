pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSDiskUtility

// Info: every property Disk Utility knows of the chosen disk or volume, a name and its
// value on each line, as Disk Utility's Info window lists them.
Sheet {
    id: sheet

    required property var host
    readonly property var info: host.info
    readonly property var lines: {
        const keys = Object.keys(info).filter(k => k !== "parts" && k !== "path" && !k.startsWith("can"));
        const names = {
            name: "Name", kind: "Kind", subtitle: "Description", detail: "Detail", device: "BSD Device Node", devicePath: "Device Path",
            capacity: "Capacity", connection: "Connection", system: "System Volume", readOnly: "Read-Only", location: "Location",
            partitionMap: "Partition Map", childCount: "Child Count", freeSize: "Free Space", smart: "S.M.A.R.T. Status",
            scheme: "Scheme", format: "File System Personality", type: "File System Type", label: "Volume Name", uuid: "Volume UUID",
            mountPoint: "Mount Point", mounted: "Mounted", partitionType: "Partition Type", partitionNumber: "Partition Number",
            parent: "Whole Disk", used: "Used Space", available: "Available Space", fsSize: "Total Space"
        };
        const sizes = ["capacity", "freeSize", "used", "available", "fsSize"];
        return keys.map(k => {
            let v = info[k];
            if (sizes.indexOf(k) >= 0) {
                v = host.bytes(v) + (v >= 0 ? " (" + Number(v).toLocaleString(Qt.locale(), "f", 0) + " bytes)" : "");
            } else if (typeof v === "boolean") {
                v = v ? "Yes" : "No";
            } else if (k === "parent") {
                v = host.nameOf(v) || v;
            }
            return [names[k] || k, String(v === undefined || v === "" ? "—" : v)];
        }).sort((a, b) => a[0].localeCompare(b[0]));
    }

    width: 520
    height: 420

    Column {
        width: parent.width
        height: parent.height
        spacing: 10

        Text {
            text: (sheet.info.name || "") + " Information"
            font.pixelSize: WindowMetrics.body
            font.weight: Font.Bold
            color: Tokens.colors.labelsPrimary
        }
        ListView {
            width: parent.width
            height: parent.height - 70
            clip: true
            model: sheet.lines
            T.ScrollBar.vertical: ScrollBar {}
            delegate: Rectangle {
                required property var modelData
                required property int index
                width: ListView.view.width
                height: 22
                color: index % 2 === 1 ? Tokens.colors.fillsOpaqueQuaternary : "transparent"
                radius: 5
                Text {
                    x: 8
                    width: 180
                    anchors.verticalCenter: parent.verticalCenter
                    text: parent.modelData[0] + ":"
                    elide: Text.ElideRight
                    font.pixelSize: Tokens.calloutRegular.pixelSize
                    color: Tokens.colors.labelsSecondary
                }
                TextInput {
                    x: 196
                    width: parent.width - x - 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: parent.modelData[1]
                    readOnly: true
                    selectByMouse: true
                    clip: true
                    font.pixelSize: Tokens.calloutRegular.pixelSize
                    color: Tokens.colors.labelsPrimary
                }
            }
        }
        PushButton {
            anchors.right: parent.right
            text: "Done"
            style: PushButton.Preferred
            onClicked: sheet.close()
        }
    }
}
