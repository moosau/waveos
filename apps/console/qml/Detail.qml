pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSConsole

// The detail pane under the list, as Console's: for a message its process and unit as a
// title, a line of its subsystem, category and number with its full time at the right, a
// rule, and the whole message in a fixed-width face, which can be chosen and copied; for a
// report its whole text.
Item {
    id: detail

    required property var host
    readonly property var entry: {
        journal.countChanged;
        return host.messages && host.selectedRow >= 0 ? journal.message(host.selectedRow) : ({});
    }
    readonly property string reportText: !host.messages && host.selectedRow >= 0 && host.selectedRow < host.reportList.length
                                         ? journal.report(host.view, host.reportList[host.selectedRow].id) : ""

    clip: true

    Item {
        anchors.fill: parent
        visible: detail.host.messages && detail.entry.process !== undefined

        Text {
            x: Look.detailX
            y: Look.detailTitleY - height / 2
            width: parent.width - 2 * Look.detailX
            text: (detail.entry.process || "") + (detail.entry.subsystem ? " (" + detail.entry.subsystem + ")" : "")
            elide: Text.ElideRight
            font.pixelSize: Look.detailTitleSize
            font.weight: Font.DemiBold
            color: Tokens.colors.labelsPrimary
        }
        Row {
            x: Look.detailX
            y: Look.detailLineY - height / 2
            spacing: 8
            Repeater {
                model: [["Subsystem:", detail.entry.subsystem], ["Category:", detail.entry.category],
                        ["PID:", detail.entry.pid], ["Type:", detail.entry.type]]
                Text {
                    required property var modelData
                    visible: !!modelData[1]
                    text: modelData[0] + " " + modelData[1]
                    font.pixelSize: Look.fontSize
                    color: Tokens.colors.labelsPrimary
                }
            }
        }
        Text {
            anchors.right: parent.right
            anchors.rightMargin: Look.detailX + 8
            y: Look.detailLineY - height / 2
            text: detail.entry.timestamp || ""
            font.pixelSize: Look.fontSize
            font.features: { "tnum": 1 }
            color: Tokens.colors.labelsPrimary
        }
        Rectangle {
            x: Look.detailX
            y: Look.detailRuleY
            width: parent.width - 2 * Look.detailX - 8
            height: 1
            color: Tokens.colors.labelsQuaternary
        }
        Scrolled {
            y: Look.detailRuleY + 8
            height: parent.height - y
            text: detail.entry.message || ""
        }
    }

    Scrolled {
        visible: !detail.host.messages
        y: 8
        height: parent.height - y
        text: detail.reportText
    }

    // Text that can be chosen and copied, scrolling when it is longer than the pane.
    component Scrolled: Flickable {
        id: flick
        property alias text: edit.text
        x: Look.detailX
        width: parent.width - 2 * Look.detailX
        contentWidth: width
        contentHeight: edit.implicitHeight + 16
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        T.ScrollBar.vertical: ScrollBar {}

        TextEdit {
            id: edit
            x: 5
            y: 10
            width: flick.width - 10
            readOnly: true
            selectByMouse: true
            wrapMode: TextEdit.WrapAnywhere
            font.family: "monospace"
            font.pixelSize: Look.fontSize
            color: Tokens.colors.labelsPrimary
            selectionColor: Tokens.colors.accent
            selectedTextColor: Tokens.colors.labelsWhite
        }
    }
}
