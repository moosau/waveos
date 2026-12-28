import QtQuick
import WaveOS.Design
import WaveOSSettings

// A group of settings: the design system's FormSection, its rows in a rounded box with its
// title over it. A group with a title starts a new section and stands further from what is
// above it, as in Settings (Look.headingSpace), and its title is Settings'
// heading, 13-point bold in the label colour, rather than the kit's smaller grey group
// title.
FormSection {
    id: group

    width: parent ? parent.width : 0
    topPadding: title === "" ? 0 : group.Positioner.isFirstItem ? Look.firstHeadingSpace : Look.headingSpace

    fill: Look.sectionFill
    outline: Look.sectionOutline
    heading.font: Tokens.headlineRegular
    heading.color: Tokens.colors.labelsPrimary
    heading.opacity: 1
    heading.bottomPadding: Look.headingBelow
}
