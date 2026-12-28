import QtQuick
import WaveOS.Design

// A group of a settings form: the kit's Form Group, as its example window lays one out,
// a faint rounded panel holding FormRows one under the other, a hairline between them, with
// an optional title over it. Sections follow one another in a column spaced by
// Tokens.formLooks.sectionSpacing, inside the content's margin (contentPadding).
//
//     Column {
//         padding: Tokens.formLooks.contentPadding[0]
//         spacing: Tokens.formLooks.sectionSpacing
//         FormSection {
//             width: parent.width - 2 * parent.padding
//             title: "Appearance"
//             FormRow { title: "Show in menu bar"; Switch { checked: true } }
//             FormRow { title: "Size"; subtitle: "Of the icons"; TrailingAccessory { text: "Large" } }
//         }
//     }
Column {
    id: section

    property alias heading: headingLabel
    property color fill: colors[look.groupFill[0]]
    property color outline: colors.borderHairline
    property string title
    property bool dark: Tokens.dark
    default property alias rows: box.data

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property var look: Tokens.formLooks
    readonly property var titleLook: Tokens.listLooks.groupTitle

    // The title: the kit's Group Title type, set in to where the rows' text starts.
    Text {
        id: headingLabel
        visible: section.title !== ""
        width: parent.width
        leftPadding: section.look.groupPadding[3]
        bottomPadding: section.titleLook.padding[2]
        text: section.title
        color: section.colors[section.titleLook.label[0]]
        opacity: section.titleLook.label[1]
        font.pixelSize: section.titleLook.font.size
        font.weight: section.titleLook.font.weight
        elide: Text.ElideRight
    }

    Item {
        width: parent.width
        height: box.implicitHeight

        SquircleRect {
            anchors.fill: parent
            radius: section.look.groupRadius
            color: section.fill
            opacity: section.look.groupFill[1]
            border.width: 1
            border.color: section.outline
        }

        Column {
            id: box

            x: section.look.groupPadding[3]
            width: parent.width - section.look.groupPadding[1] - section.look.groupPadding[3]
            topPadding: section.look.groupPadding[0]
            bottomPadding: section.look.groupPadding[2]
        }
    }
}
