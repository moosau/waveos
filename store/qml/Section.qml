import QtQuick
import WaveOS.Design
import WaveOSStore

// The start of a section of a page: a hairline across the page, the section's name in
// 22-point bold under it, and at the right, on the same line, a link in the accent (See
// All, Update All, Version History) if it has one. What follows is laid under it by the
// page, `rowsTop` under its top.
Item {
    id: section

    property string title
    property string link
    // Whether it starts with the hairline (the first section under a page's name does not).
    property bool rule: true

    readonly property real titleBaseline: (rule ? Look.sectionTitleBaseline : 0)
    readonly property real rowsTop: titleBaseline + Look.sectionRowsGap

    signal linkClicked()

    implicitHeight: titleBaseline + Look.sectionRowsGap

    Hairline {
        visible: section.rule
        width: parent.width
    }
    Text {
        x: Look.textInset
        y: section.titleBaseline - baselineOffset
        width: parent.width - x - (linkText.visible ? linkText.implicitWidth + 16 : 0)
        text: section.title
        elide: Text.ElideRight
        color: Tokens.colors.labelsPrimary
        font: Look.sectionTitleFont
    }
    Text {
        id: linkText
        visible: section.link !== ""
        anchors.right: parent.right
        anchors.rightMargin: Look.linkEnd
        y: section.titleBaseline - baselineOffset
        text: section.link
        color: Tokens.colors.accent
        font.pixelSize: Look.seeAllSize

        MouseArea {
            anchors.fill: parent
            onClicked: section.linkClicked()
        }
    }
}
