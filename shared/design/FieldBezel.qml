import QtQuick
import WaveOS.Design

// The backing of a field (text field, search field, combo box, a stepper's field), in
// WaveOS's Liquid Glass form: a calm control tint (rgba(0,0,0,0.055) Light /
// rgba(255,255,255,0.085) Dark), a crisp 1px hairline border and the accent focus halo
// when focused. `look` is an entry of Tokens.fieldLooks or Tokens.searchFieldBezelLooks.
Item {
    id: field

    property var look
    property real radius: 0
    property Palette colors
    // The focus ring: the look's own (the kit's focused variant), or forced on.
    property bool focusRingVisible: look.focused
    // The ring's colour: the accent, unless the field's app tints it (Notes' amber search).
    property color focusColor: colors ? colors.accent : "transparent"

    // WaveOS's continuous corners (SquircleRect): the fill and its hairline border.
    SquircleRect {
        anchors.fill: parent
        radius: field.radius
        color: field.look.fill ? field.colors[field.look.fill] : "transparent"
        opacity: field.look.fillOpacity
        border.width: 1
        border.color: field.colors.borderHairline

        Behavior on color { ColorAnimation { duration: Motion.instant; easing.type: Motion.outCubic } }
        Behavior on opacity { NumberAnimation { duration: Motion.instant; easing.type: Motion.outCubic } }
    }

    FocusRing {
        anchors.fill: parent
        visible: field.focusRingVisible
        radius: field.radius
        color: field.focusColor
    }
}
