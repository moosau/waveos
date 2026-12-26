pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design

// A text field: the kit's Text Field, a white field with a one point ring, at any of the
// five sizes. Idle, focused (the kit's focus ring and its blue insertion point) and
// disabled are the kit's variants: the backing from Tokens.fieldLooks, the insertion point
// from Tokens.textFieldLooks; the text's colours are WaveOS's, measured. `placeholderText`
// shows while it is empty.
T.TextField {
    id: control

    property int controlSize: Design.Medium
    property bool dark: Tokens.dark
    property bool windowActive: Tokens.alwaysActive || Window.active
    // The focus ring: a field shows it whenever it has the focus, as WaveOS's do.
    property bool focusRingVisible: activeFocus

    // T.TextField is not a Control: it has neither of these, which the placeholder and
    // the glyphs are laid out by.
    readonly property bool mirrored: LayoutMirroring.enabled
    readonly property real availableWidth: Math.max(0, width - leftPadding - rightPadding)

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property Metrics metrics: Tokens.metrics(controlSize)
    readonly property string kitState: !enabled ? "disabled" : focusRingVisible ? "focused" : "idle"
    readonly property var look: Tokens.textFieldLooks[kitState]

    implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset,
                            contentWidth + leftPadding + rightPadding, 120)
    implicitHeight: metrics.globalHeight
    // WaveOS starts the text 6 points in at the regular size, 2 nearer the edge than the
    // kit: measured.
    leftPadding: Math.min(metrics.fieldsInsetLeft, 6)
    rightPadding: metrics.fieldsInsetRight
    topPadding: 0
    bottomPadding: 0
    verticalAlignment: TextInput.AlignVCenter

    font.weight: Tokens.controlLabel.weight
    font.pixelSize: metrics.globalFontSize
    // The text is labelColor (85%), and tertiaryLabelColor (25%) when disabled; the
    // placeholder secondaryLabelColor (50%, 55% in Dark), disabled too: measured as above.
    // The kit's are vibrant greys, and its text does not dim when disabled.
    color: colors[enabled ? "labelsPrimary" : "labelsTertiary"]
    selectionColor: Qt.rgba(colors.accent.r, colors.accent.g, colors.accent.b, 0.25)
    selectedTextColor: color
    placeholderTextColor: colors.labelsSecondary

    // The kit's insertion point: a rounded bar of the accent, as tall as its Cursor
    // measurement, blinking as Qt's does.
    cursorDelegate: Rectangle {
        id: cursor

        width: control.look.cursorWidth ?? Tokens.textFieldLooks.focused.cursorWidth
        height: control.metrics.cursorHeight
        radius: width / 2
        color: control.colors[Tokens.textFieldLooks.focused.cursor]
        visible: control.activeFocus && control.selectionStart === control.selectionEnd && blink.on

        Timer {
            id: blink

            property bool on: true

            interval: Qt.styleHints.cursorFlashTime / 2
            running: control.activeFocus && Qt.styleHints.cursorFlashTime > 0
            repeat: true
            onRunningChanged: on = true
            onTriggered: on = !on
        }
        Connections {
            target: control
            function onCursorPositionChanged() { blink.on = true; blink.restart(); }
        }
    }

    // The placeholder, while the field is empty (Qt's TextField leaves drawing it to the
    // style).
    Text {
        x: control.leftPadding
        width: control.availableWidth
        height: control.height
        visible: !control.length && !control.preeditText && control.placeholderText
        text: control.placeholderText
        font: control.font
        color: control.placeholderTextColor
        verticalAlignment: Text.AlignVCenter
        horizontalAlignment: control.effectiveHorizontalAlignment
        elide: Text.ElideRight
    }

    background: FieldBezel {
        implicitWidth: 120
        implicitHeight: control.metrics.globalHeight
        look: Tokens.fieldLooks[control.kitState]
        radius: control.metrics.globalRadius
        colors: control.colors
        focusRingVisible: control.focusRingVisible
    }
}
