import QtQuick
import WaveOS.Design
import WaveOSFiles

// The heading of a group of items (View > Use Groups, and Recents by the date things were
// opened): its name ("Previous 30 Days") in 16-point semibold at the left, Show Less (or
// Show All, when the group is cut to one row) in 11-point grey at the right, and a hairline
// under it, on the window's colour, so that what scrolls under it is hidden, as WaveOS's
// Files draws it in the icon view. The list view's are smaller: 13 points, no Show Less.
Item {
    id: header

    property string title
    // The icon view's (larger, with Show Less) or the list view's.
    property bool large: true
    property bool showsToggle: false
    property bool collapsed: false
    property bool windowActive: Tokens.alwaysActive || Window.active

    signal toggled()

    readonly property int textSize: large ? Look.groupHeaderSize : Look.listGroupHeaderSize

    height: large ? Look.groupHeaderHeight : Look.listGroupHeaderHeight

    Rectangle {
        anchors.fill: parent
        color: Tokens.colors.windowBackground
    }

    Text {
        id: name
        x: Look.groupHeaderX
        y: (header.large ? Look.groupHeaderBaseline : Look.listGroupHeaderBaseline) - baselineOffset
        width: Math.max(0, (toggle.visible ? toggle.x - 12 : header.width - 12) - x)
        elide: Text.ElideRight
        textFormat: Text.PlainText
        text: header.title
        font.pixelSize: header.textSize
        font.weight: Tokens.textWeight(header.textSize, Font.DemiBold)
        font.letterSpacing: Tokens.textSpacing(header.textSize)
        color: header.windowActive ? Tokens.colors.labelsPrimary : Look.ink(Look.groupHeaderInkInactive)
    }

    Text {
        id: toggle
        visible: header.showsToggle
        x: header.width - Look.groupToggleEnd - width
        y: Look.groupToggleBaseline - baselineOffset
        text: header.collapsed ? "Show All" : "Show Less"
        font.pixelSize: Look.groupToggleSize
        font.letterSpacing: Tokens.textSpacing(Look.groupToggleSize)
        color: header.windowActive ? Tokens.colors.labelsSecondary : Look.ink(Look.groupToggleInkInactive)
        opacity: toggleTap.pressed ? 0.6 : 1

        TapHandler {
            id: toggleTap
            margin: 6
            onTapped: header.toggled()
        }
    }

    // The hairline under it, from the sidebar's glass to short of the scroll bar.
    Rectangle {
        x: -Look.contentGap
        y: header.height - 1
        width: header.width + Look.contentGap - Look.groupRuleEnd
        height: 1
        color: Look.ink(Tokens.dark ? Look.groupRuleInkDark : Look.groupRuleInk)
    }
}
