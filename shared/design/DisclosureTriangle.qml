import QtQuick
import QtQuick.Templates as T
import WaveOS.Design

// The chevron that opens and closes a group: pointing right while closed, down while
// open (`checked`). `style` is which of the kit's it is: a sidebar folder's (_Disclosure -
// Folder), a sidebar section header's (_Disclosure - Header), or a form row's (_Chevron).
// Each is the kit's size and colour, from Tokens.disclosureLooks; none has a backing or a
// look of its own when held.
T.AbstractButton {
    id: control

    enum Style {
        Folder,
        Header,
        Chevron
    }

    property int style: DisclosureTriangle.Folder
    property bool dark: Tokens.dark
    property bool windowActive: Tokens.alwaysActive || Window.active
    property bool focusRingVisible: visualFocus

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property string kind: ["folder", "header", "chevron"][style]
    readonly property var look: Tokens.disclosureLooks[kind + (checked ? ".open" : ".closed")]
    // The chevron's colour: the kit's, unless what it lies on asks for another (white on a row
    // chosen in the accent).
    property color color: colors[look.glyphColor]
    readonly property string boxName: "disclosure" + kind[0].toUpperCase() + kind.slice(1)

    checkable: true
    focusPolicy: Qt.TabFocus
    implicitWidth: Tokens[boxName + "Width"]
    implicitHeight: Tokens[boxName + "Height"]
    padding: 0
    opacity: enabled ? 1 : 0.5

    contentItem: Item {
        Glyph {
            anchors.centerIn: parent
            name: control.look.glyph
            size: control.look.glyphSize
            weight: control.look.glyphWeight
            color: control.color
            opacity: control.look.glyphOpacity
        }
    }

    background: FocusRing {
        visible: control.focusRingVisible
        radius: 2
        color: control.colors.accent
    }
}
