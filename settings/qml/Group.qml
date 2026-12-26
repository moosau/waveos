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

    // The section's title, the first of its children.
    readonly property Text heading: children.length > 0 ? children[0] : null
    Binding {
        target: group.heading
        property: "font"
        value: Tokens.headlineRegular
    }
    Binding {
        target: group.heading
        property: "color"
        value: Tokens.colors.labelsPrimary
    }
    Binding {
        target: group.heading
        property: "opacity"
        value: 1
    }
    // The box 13.5 under the heading's line.
    Binding {
        target: group.heading
        property: "bottomPadding"
        value: Look.headingBelow
    }
}
