import QtQuick
import QtQuick.Templates as T
import WaveOS.Design

// The heading of a table's column: the kit's Column Header, small type over the column,
// bold with the sort order's chevron when the table is sorted by it. The first column's
// heading is set in further, over the rows' icons; the others have a line before them.
// Pressing it is asking to sort by it.
T.AbstractButton {
    id: control

    property bool dark: Tokens.dark
    // The table's first column.
    property bool first: false
    // Whether the table is sorted by this column, and which way.
    property bool sorted: false
    property int sortOrder: Qt.AscendingOrder

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property var look: Tokens.listLooks.columnHeader[(first ? "first" : "middle") + "." + (sorted ? "selected" : "plain")]

    function tint(pair) {
        const c = colors[pair[0]];
        return Qt.rgba(c.r, c.g, c.b, c.a * pair[1]);
    }

    implicitWidth: leftPadding + implicitContentWidth + rightPadding
    implicitHeight: look.height
    topPadding: look.padding[0]
    bottomPadding: look.padding[2]
    leftPadding: look.labelPadding[3]
    rightPadding: look.labelPadding[1]
    focusPolicy: Qt.NoFocus

    font.pixelSize: look.font.size
    font.weight: look.font.weight

    contentItem: Item {
        implicitWidth: label.implicitWidth + (arrow.visible ? arrow.width : 0)
        implicitHeight: control.look.font.lineHeight

        Text {
            id: label

            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - (arrow.visible ? arrow.width : 0)
            text: control.text
            font: control.font
            color: control.tint(control.look.label)
            elide: Text.ElideRight
        }
        Glyph {
            id: arrow

            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: control.look.sortWidth
            height: control.look.sortWidth
            visible: control.look.sort !== null
            kind: control.sortOrder === Qt.AscendingOrder ? "chevronUp" : "chevronDown"
            size: control.look.sortFont ? control.look.sortFont.size : control.font.pixelSize
            weight: control.look.sortFont ? control.look.sortFont.weight : Font.Normal
            color: control.look.sort ? control.tint(control.look.sort) : "transparent"
        }
    }

    background: Item {
        // The line under the headings.
        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: 1
            color: control.tint(control.look.border)
        }
        // The line before a column that is not the first, as tall as its label's row.
        Rectangle {
            visible: control.look.divider !== null
            y: control.topPadding
            width: 1
            height: parent.height - control.topPadding - control.bottomPadding
            color: control.look.divider ? control.tint(control.look.divider) : "transparent"
        }
    }
}
