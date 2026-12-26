import QtQuick
import WaveOS.Design
import WaveOSFiles

// An item's name under its icon: 12 on 15, in two lines at most, the middle of a longer
// name left out of the second line ("InitiateSingleEntry / Paymen…26-2.pdf"); selected,
// on a pill of the accent (grey in a window not in use) in white. View Options can make it
// larger or smaller, and put it at the icon's right, set to the left.
Item {
    id: root

    property string text
    property bool selected: false
    property bool windowActive: Tokens.alwaysActive || Window.active
    property bool dimmed: false
    property real maxWidth: Look.iconLabelWidth
    property int lines: 2
    property int pixelSize: Look.iconLabelSize
    property real lineHeight: Look.iconLabelLine
    // At the icon's right: set to the left of its room.
    property bool leftAligned: false

    readonly property string shown: FileOps.twoLineName(text, pixelSize, maxWidth - 2 * pad, lines)
    readonly property real pad: 3
    readonly property var selectedLook: Tokens.listLooks[windowActive ? "selected" : "selectedInactive"]
    readonly property real textWidth: label.contentWidth

    function tint(pair) {
        const c = Tokens.colors[pair[0]];
        return Qt.rgba(c.r, c.g, c.b, c.a * pair[1]);
    }

    implicitWidth: label.contentWidth + 2 * pad
    implicitHeight: label.contentHeight

    Rectangle {
        x: root.leftAligned ? label.x - root.pad - 1 : label.x + (label.width - width) / 2
        y: label.y - 1
        width: label.contentWidth + 2 * root.pad + 2
        height: label.contentHeight + 2
        radius: Look.labelPillRadius
        visible: root.selected
        color: root.tint(root.selectedLook.fill)
    }

    Text {
        id: label
        x: root.leftAligned ? root.pad : (parent.width - width) / 2
        width: root.leftAligned ? root.maxWidth - 2 * root.pad : root.maxWidth
        horizontalAlignment: root.leftAligned ? Text.AlignLeft : Text.AlignHCenter
        text: root.shown
        textFormat: Text.PlainText
        font.pixelSize: root.pixelSize
        lineHeight: root.lineHeight
        lineHeightMode: Text.FixedHeight
        color: root.selected ? root.tint(root.selectedLook.label) : Look.ink(Look.iconLabelInk)
        opacity: root.dimmed ? 0.5 : 1
    }
}
