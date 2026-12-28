pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design
import WaveOSDiskUtility

// The chosen disk or volume, as Disk Utility shows it: its picture, its name in large type,
// its kind and format under it (and the system it holds), its capacity in a box at the
// right; under a rule the bar of its space (a volume's Used and Free; a disk's partitions
// and the room in none) with a legend under it; and the box of its figures in two columns.
Item {
    id: overview

    required property var host
    required property var info
    readonly property bool isDisk: info.kind === "disk"
    readonly property real leftEdge: Look.contentX
    readonly property color boxLine: Tokens.dark ? Look.boxLineDark : Look.boxLineLight
    readonly property real rightEdge: width - Look.contentEnd
    readonly property var parts: info.parts || []
    readonly property real total: parts.reduce((s, p) => s + p.size, 0)

    visible: info.kind !== undefined

    readonly property var rows: isDisk
        ? [["Location:", info.location], ["Capacity:", host.bytes(info.capacity)], ["Connection:", info.connection],
           ["Child count:", String(info.childCount)], ["Partition Map:", info.partitionMap], ["Type:", "Disk"],
           ["S.M.A.R.T. status:", info.smart], ["Device:", info.device], ["Free:", host.bytes(info.freeSize)],
           ["", ""]]
        : [["Mount Point" + (info.readOnly ? " (Read-Only):" : ":"), info.mountPoint || "Not Mounted"],
           ["Type:", info.subtitle], ["Capacity:", host.bytes(info.capacity)], ["Owners:", info.mounted ? "Enabled" : "—"],
           ["Available:", host.bytes(info.available)], ["Connection:", info.connection],
           ["Used:", host.bytes(info.used)], ["Device:", info.device],
           ["UUID:", info.uuid || "—"], ["Label:", info.label || "—"]]

    Image {
        x: Look.pictureX
        y: Look.pictureY - Look.toolbarHeight
        width: Look.pictureSize
        height: Look.pictureSize
        sourceSize: Qt.size(Look.pictureSize * 2, Look.pictureSize * 2)
        source: overview.info.connection === "Disk Image" && overview.isDisk ? "qrc:/images/disk-image.svg"
              : overview.info.connection === "USB" || overview.info.connection === "Secure Digital" ? "qrc:/images/drive-external.svg"
              : "qrc:/images/drive-internal.svg"
    }
    Text {
        x: Look.nameX
        y: Look.nameY - Look.toolbarHeight - height / 2
        width: capacityBox.x - x - 16
        text: overview.info.name || ""
        elide: Text.ElideRight
        font.pixelSize: Look.nameSize
        font.weight: Font.Bold
        color: Tokens.colors.labelsPrimary
    }
    Text {
        x: Look.nameX
        y: Look.subtitleY - Look.toolbarHeight - height / 2
        width: capacityBox.x - x - 16
        text: overview.info.subtitle || ""
        elide: Text.ElideRight
        font.pixelSize: WindowMetrics.body
        color: Tokens.colors.labelsSecondary
    }
    Text {
        x: Look.nameX
        y: Look.detailY - Look.toolbarHeight - height / 2 + 2
        width: capacityBox.x - x - 16
        text: overview.info.detail || ""
        elide: Text.ElideMiddle
        font.pixelSize: WindowMetrics.caption
        color: Tokens.colors.labelsSecondary
    }

    Rectangle {
        id: capacityBox
        x: overview.rightEdge - width
        y: Look.capacityY - Look.toolbarHeight
        width: Math.max(Look.capacityWidth, capacityText.implicitWidth + 24)
        height: Look.capacityHeight
        radius: 3
        color: "transparent"
        border.width: 1
        border.color: Tokens.colors.labelsTertiary
        Text {
            id: capacityText
            anchors.centerIn: parent
            text: overview.host.bytes(overview.info.capacity)
            font.pixelSize: 18
            color: Tokens.colors.labelsSecondary
        }
    }
    Text {
        anchors.horizontalCenter: capacityBox.horizontalCenter
        y: Look.captionY - Look.toolbarHeight - height / 2
        visible: overview.isDisk
        text: (overview.info.childCount === 1 ? "1 VOLUME" : (overview.info.childCount || 0) + " VOLUMES")
        font.pixelSize: 9
        font.letterSpacing: 0.3
        color: Tokens.colors.labelsSecondary
    }

    Rectangle {
        x: overview.leftEdge - 7.5
        y: Look.ruleY - Look.toolbarHeight
        width: overview.rightEdge - x
        height: 1
        color: Tokens.colors.labelsQuaternary
    }

    // The bar.
    Rectangle {
        id: bar
        x: overview.leftEdge - 6
        y: Look.barY - Look.toolbarHeight
        width: overview.rightEdge - x - 6
        height: Look.barHeight
        radius: 4
        visible: overview.parts.length > 0
        color: Tokens.dark ? Qt.rgba(1, 1, 1, 0.06) : "white"
        border.width: 1
        border.color: overview.boxLine
        clip: true

        Row {
            x: 1
            y: 1
            height: parent.height - 2
            Repeater {
                model: overview.parts
                Rectangle {
                    required property var modelData
                    required property int index
                    width: overview.total > 0 ? Math.max(modelData.size > 0 ? 2 : 0, (bar.width - 2) * modelData.size / overview.total) : 0
                    height: parent.height
                    color: modelData.free ? "transparent" : Look.partColors[index % Look.partColors.length]
                    radius: 2
                }
            }
        }
    }
    // Its legend.
    Repeater {
        model: overview.parts.slice(0, 4)
        Item {
            id: legend
            required property var modelData
            required property int index
            x: overview.leftEdge - 6 + index * Math.min(Look.legendSpacing, (overview.rightEdge - overview.leftEdge) / Math.max(3, overview.parts.length))
            y: Look.legendY - Look.toolbarHeight - 8
            width: 200
            height: 40
            Rectangle {
                y: 3
                width: 10
                height: 10
                radius: 3
                color: legend.modelData.free ? "transparent" : Look.partColors[legend.index % Look.partColors.length]
                border.width: legend.modelData.free ? 1 : 0
                border.color: Tokens.colors.labelsTertiary
            }
            Text {
                x: 16
                y: 8 - height / 2
                width: 180
                text: legend.modelData.label
                elide: Text.ElideRight
                font.pixelSize: WindowMetrics.caption
                font.weight: Font.Bold
                color: Tokens.colors.labelsPrimary
            }
            Text {
                x: 16
                y: Look.legendValueY - Look.legendY + 8 - height / 2
                text: overview.host.bytes(legend.modelData.size)
                font.pixelSize: WindowMetrics.caption
                color: Tokens.colors.labelsSecondary
            }
        }
    }

    // The figures.
    Rectangle {
        id: box
        x: overview.leftEdge - 7.5
        y: Look.boxY - Look.toolbarHeight
        width: overview.rightEdge - x
        height: 5 * Look.boxRow
        radius: 4
        color: "transparent"
        border.width: 1
        border.color: overview.boxLine

        Rectangle {
            x: parent.width / 2
            y: 8
            width: 1
            height: parent.height - 16
            color: overview.boxLine
        }
        Repeater {
            model: overview.rows
            Item {
                id: cell
                required property var modelData
                required property int index
                readonly property int column: index % 2
                readonly property int line: Math.floor(index / 2)
                x: column === 0 ? 8 : box.width / 2 + 9
                y: line * Look.boxRow
                width: box.width / 2 - 17
                height: Look.boxRow
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: cell.modelData[0]
                    font.pixelSize: WindowMetrics.caption
                    color: Tokens.colors.labelsPrimary
                }
                Text {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, parent.width - 110)
                    horizontalAlignment: Text.AlignRight
                    text: cell.modelData[1] === undefined ? "" : cell.modelData[1]
                    elide: Text.ElideMiddle
                    font.pixelSize: WindowMetrics.caption
                    color: Tokens.colors.labelsPrimary
                }
                Rectangle {
                    visible: cell.line < 4
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 1
                    color: overview.boxLine
                }
            }
        }
    }
}
