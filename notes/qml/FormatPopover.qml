pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSNotes

// Format (Aa): the paragraph styles, each written in its own style, the one at the cursor
// ticked; then bold, italic, underline and strikethrough; then the bulleted and numbered
// lists and the checklist, in the Format popover.
Popover {
    id: popover

    property NoteDocument document: null

    signal done()

    arrowDirection: Popover.NorthLeft
    // A window of its own, so the window manager blurs what is under its glass.
    popupType: T.Popup.Window
    width: 270
    height: content.implicitHeight + 24

    Column {
        id: content
        x: 12
        y: 12
        width: parent.width - 24
        spacing: 2

        Repeater {
            model: [
                { name: "Title", size: 22, weight: Font.Bold },
                { name: "Heading", size: 17, weight: Font.Bold },
                { name: "Subheading", size: 15, weight: Font.DemiBold },
                { name: "Body", size: 14, weight: Font.Normal },
                { name: "Monostyled", size: 13, weight: Font.Normal, mono: true }
            ]
            delegate: Rectangle {
                id: style
                required property var modelData
                required property int index
                readonly property bool on: popover.document && popover.document.paragraphStyle === index
                width: content.width
                height: 32
                radius: 6
                color: area.containsMouse ? Tokens.colors.accent : "transparent"
                Text {
                    x: 26
                    anchors.verticalCenter: parent.verticalCenter
                    text: style.modelData.name
                    color: area.containsMouse ? "white" : Tokens.colors.labelsPrimary
                    font.pixelSize: style.modelData.size
                    font.weight: style.modelData.weight
                    font.family: style.modelData.mono ? "monospace" : Qt.application.font.family
                }
                Glyph {
                    x: 7
                    anchors.verticalCenter: parent.verticalCenter
                    width: 12
                    height: 12
                    visible: style.on
                    name: "check"
                    color: area.containsMouse ? "white" : Tokens.colors.labelsPrimary
                }
                MouseArea {
                    id: area
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        popover.document.setStyle(style.index);
                        popover.close();
                        popover.done();
                    }
                }
            }
        }

        Item { width: 1; height: 6 }

        SegmentedControl {
            width: content.width
            multiSelection: true
            model: [{ text: "B", bold: true }, { text: "I", italic: true }, { text: "U", underline: true }, { text: "S" }]
            selection: {
                const d = popover.document;
                const on = [];
                if (d && d.bold) on.push(0);
                if (d && d.italic) on.push(1);
                if (d && d.underline) on.push(2);
                if (d && d.strikeout) on.push(3);
                return on;
            }
            onActivated: index => {
                const d = popover.document;
                if (index === 0) d.toggleBold();
                else if (index === 1) d.toggleItalic();
                else if (index === 2) d.toggleUnderline();
                else d.toggleStrikeout();
            }
        }

        Item { width: 1; height: 6 }

        SegmentedControl {
            width: content.width
            multiSelection: true
            model: ["• List", "1. List", "Checklist"]
            selection: {
                const k = popover.document ? popover.document.listKind : -1;
                return k >= 0 ? [k] : [];
            }
            onActivated: index => {
                popover.document.toggleList(index);
                popover.close();
                popover.done();
            }
        }
    }
}
