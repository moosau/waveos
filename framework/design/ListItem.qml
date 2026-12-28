pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design

// A row of a list or table: the kit's List Item / Primary Column (a disclosure for a
// folder, set in by its level, its icon, its label), then a List Item / Secondary Column
// cell for each of `columns`. Selected (`highlighted`) it is the accent in the window in
// use and grey in another (the kit's Selected and Selected Inactive); `alternate` gives
// it the kit's Alternating Gray. The selection is one rounded band across the row, as
// the kit's first and last cells round their outer corners.
//
//     ListView {
//         delegate: ListItem {
//             required property int index
//             width: ListView.view.width
//             text: name; columns: [size, kind]; columnWidths: [80, 120]
//             highlighted: ListView.isCurrentItem; alternate: index % 2 === 1
//         }
//     }
T.ItemDelegate {
    id: control

    property bool dark: Tokens.dark
    property bool windowActive: Tokens.alwaysActive || Window.active
    // The secondary columns' texts, and how wide each is (the last takes what is left if
    // it is not given).
    property var columns: []
    property var columnWidths: []
    property bool alternate: false
    property bool expandable: false
    property bool expanded: false
    property int level: 0

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property var row: Tokens.listLooks.row
    readonly property var look: Tokens.listLooks[
        highlighted ? (windowActive ? "selected" : "selectedInactive") : alternate ? "alternating" : "none"]
    // How wide the primary column is: what the secondary columns leave.
    readonly property real secondaryWidth: {
        let sum = 0;
        for (let i = 0; i < columns.length; ++i) {
            sum += columnWidths[i] !== undefined ? columnWidths[i] : 0;
        }
        return sum;
    }

    function tint(pair) {
        const c = colors[pair[0]];
        return Qt.rgba(c.r, c.g, c.b, c.a * pair[1]);
    }

    implicitWidth: leftInset + leftPadding + implicitContentWidth + rightPadding + rightInset
    implicitHeight: row.height
    leftInset: row.inset
    rightInset: row.trailingInset
    leftPadding: row.inset + (expandable || level > 0 ? row.folderPadding + level * row.indent : row.padding[3])
    rightPadding: row.trailingInset
    topPadding: 0
    bottomPadding: 0
    spacing: row.spacing
    hoverEnabled: true

    font.pixelSize: row.font.size
    font.weight: Tokens.textWeight(row.font.size, row.font.weight)
    font.letterSpacing: Tokens.textSpacing(row.font.size)

    indicator: T.AbstractButton {
        x: control.row.inset + control.row.folderPadding + control.level * control.row.indent
        anchors.verticalCenter: parent.verticalCenter
        width: control.row.disclosureWidth
        height: control.row.height
        visible: control.expandable
        focusPolicy: Qt.NoFocus
        onClicked: control.expanded = !control.expanded

        contentItem: Glyph {
            kind: control.expanded ? "chevronDown" : "chevronRight"
            size: control.row.disclosureFont.size
            weight: control.row.disclosureFont.weight
            color: control.tint(control.look.disclosure)
        }
        padding: 0
        topPadding: (height - control.row.disclosureFont.size) / 2
        bottomPadding: topPadding
    }

    contentItem: Item {
        implicitWidth: primary.implicitWidth + control.secondaryWidth
        implicitHeight: control.row.font.lineHeight

        Row {
            id: primary

            // The disclosure's room, before the icon.
            x: control.expandable || control.level > 0 ? control.row.disclosureWidth + control.spacing : 0
            width: parent.width - x - control.secondaryWidth
            height: parent.height
            spacing: control.spacing

            Image {
                anchors.verticalCenter: parent.verticalCenter
                visible: control.icon.source.toString() !== ""
                width: control.row.iconSize
                height: control.row.iconSize
                source: control.icon.source
                sourceSize: Qt.size(width * 2, height * 2)
                fillMode: Image.PreserveAspectFit
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                width: primary.width - (control.icon.source.toString() !== "" ? control.row.iconSize + control.spacing : 0)
                text: control.text
                font: control.font
                color: control.tint(control.look.label)
                elide: Text.ElideRight
            }
        }

        Row {
            anchors.right: parent.right
            height: parent.height

            Repeater {
                model: control.columns

                Text {
                    required property string modelData
                    required property int index

                    anchors.verticalCenter: parent.verticalCenter
                    width: control.columnWidths[index] !== undefined ? control.columnWidths[index] : implicitWidth
                    leftPadding: control.row.cellPadding
                    rightPadding: control.row.cellPadding
                    text: modelData
                    font: control.font
                    color: control.tint(control.look.secondaryLabel)
                    elide: Text.ElideRight
                }
            }
        }
    }

    background: SquircleRect {
        radius: control.row.radius
        visible: control.look.fill !== null || (control.hovered && control.enabled)
        color: control.look.fill ? control.tint(control.look.fill)
             : control.hovered && control.enabled
             ? control.tint(["controlFill", control.dark ? 0.06 : 0.04])
             : "transparent"

        Behavior on color { ColorAnimation { duration: Motion.instant; easing.type: Motion.outCubic } }
    }
}
