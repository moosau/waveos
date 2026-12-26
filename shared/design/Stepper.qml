pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design

// A stepper: the kit's steppers, two small buttons one over the other that count a value
// up and down. Built on SpinBox, so `value`, `from`, `to`, `stepSize`, `editable` and the
// keyboard are Qt's. `style` is which of the kit's four it is: the buttons alone, or with
// a field for the value (the buttons inside its end, or beside it), or the form's (a
// field with the buttons inside it, which shows the focus ring). Every state (idle, the
// top or bottom one held, disabled; focused for the form's; in the window in use or
// another) is the kit's variant, from Tokens.stepperLooks.
T.SpinBox {
    id: control

    enum Style {
        // Stepper/No Field: the buttons alone.
        NoField,
        // Stepper/Inside Field: a field with the buttons inside its end.
        InsideField,
        // Stepper/Outside Field: a field and the buttons beside it.
        OutsideField,
        // _Form Stepper: the form's field with the buttons inside it.
        Form
    }

    property int style: Stepper.InsideField
    property int controlSize: Design.Medium
    property bool dark: Tokens.dark
    property bool windowActive: Tokens.alwaysActive || Window.active
    property bool focusRingVisible: activeFocus && style !== Stepper.NoField
    // Which button is held; settable, so the gallery can show it.
    property bool upPressed: up.pressed
    property bool downPressed: down.pressed

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property Metrics metrics: Tokens.metrics(controlSize)
    readonly property string kind: ["noField", "insideField", "outsideField", "form"][style]
    readonly property string kitState: !enabled ? "disabled" : upPressed ? "upClicked" : downPressed ? "downClicked"
                                     : style === Stepper.Form && focusRingVisible ? "focused" : "idle"
    // The form's has no window states in the kit: it is the same in either.
    readonly property var look: Tokens.stepperLooks[[kind, kitState, windowActive || style === Stepper.Form
                                                     ? "active" : "inactive"].join(".")]
    readonly property bool hasField: style !== Stepper.NoField
    // Measured, the buttons alone: 26 points
    // tall at the regular size, 2 more than the kit's; their grey black, or white in Dark, at
    // 7.7% (the kit has 5%), and the line between them the same at 9.6% over it (the kit's
    // 12.2%); the chevrons secondaryLabelColor (50%, 55% in Dark), not labelColor.
    readonly property real fillOpacity: Tokens.dark ? 0.085 : 0.055
    readonly property real separatorOpacity: enabled ? (Tokens.dark ? 0.13 : 0.10) : look.separatorOpacity
    readonly property string chevronColor: look.chevronColor === "labelsPrimary" ? "labelsSecondary" : look.chevronColor
    // The buttons' column: at the end of the field, or the whole control.
    readonly property real buttonsX: mirrored ? 0 : width - metrics.stepperWidth
    // The field: the whole control, less the buttons and the kit's gap when beside it.
    readonly property real fieldWidth: style === Stepper.OutsideField
                                       ? width - metrics.stepperWidth - Tokens.stepperFieldSpacing : width

    editable: hasField
    implicitWidth: style === Stepper.NoField ? metrics.stepperWidth : style === Stepper.Form ? 64 : 120
    implicitHeight: style === Stepper.NoField ? metrics.globalHeight + 2 : metrics.globalHeight
    leftPadding: hasField ? (mirrored ? metrics.stepperWidth + (width - fieldWidth) : 0) + metrics.fieldsInsetLeft : 0
    rightPadding: hasField ? (mirrored ? 0 : width - fieldWidth + metrics.stepperWidth) + metrics.fieldsInsetRight : 0
    topPadding: 0
    bottomPadding: 0

    font.weight: Tokens.controlLabel.weight
    font.pixelSize: metrics.globalFontSize

    contentItem: TextInput {
        visible: control.hasField
        text: control.displayText
        font: control.font
        color: control.colors[control.look.text ?? Tokens.textFieldLooks[control.enabled ? "idle" : "disabled"].text]
        selectionColor: Qt.rgba(control.colors.accent.r, control.colors.accent.g, control.colors.accent.b, 0.25)
        selectedTextColor: color
        horizontalAlignment: Qt.AlignLeft
        verticalAlignment: Qt.AlignVCenter
        readOnly: !control.editable
        validator: control.validator
        inputMethodHints: control.inputMethodHints
        clip: width < implicitWidth
        cursorDelegate: Rectangle {
            width: Tokens.textFieldLooks.focused.cursorWidth
            height: control.metrics.cursorHeight
            radius: width / 2
            color: control.colors[Tokens.textFieldLooks.focused.cursor]
            visible: control.activeFocus
        }
    }

    up.indicator: Half {
        upper: true
        layers: control.look.up
        layersOpacity: control.look.upOpacity
    }
    down.indicator: Half {
        upper: false
        layers: control.look.down
        layersOpacity: control.look.downOpacity
    }

    background: Item {
        implicitWidth: control.implicitWidth
        implicitHeight: control.implicitHeight

        FieldBezel {
            visible: control.hasField
            x: control.mirrored ? control.width - control.fieldWidth : 0
            width: control.fieldWidth
            height: parent.height
            look: Tokens.fieldLooks[!control.enabled ? "disabled" : control.focusRingVisible ? "focused" : "idle"]
            radius: control.metrics.globalRadius
            colors: control.colors
            focusRingVisible: control.focusRingVisible
        }

        // The line between the two buttons.
        Rectangle {
            x: control.buttonsX + (control.metrics.stepperWidth - width) / 2
            y: (parent.height - height) / 2
            width: control.metrics.stepperWidthSeparator
            height: 1
            radius: height / 2
            color: control.colors[control.look.separator]
            opacity: control.separatorOpacity
        }
    }

    // One of the two buttons: its half of the stepper's backing, and its chevron. The
    // backing's outer corners are the kit's Stepper radius; the inner ones are square,
    // and so are those against the field when the buttons are inside it.
    component Half: Item {
        id: half

        property bool upper
        property var layers
        property real layersOpacity

        readonly property bool inside: control.style === Stepper.InsideField || control.style === Stepper.Form

        x: control.buttonsX
        y: upper ? 0 : control.height / 2
        width: control.metrics.stepperWidth
        height: control.height / 2
        clip: true

        Bezel {
            // Twice as tall as the half, so only its own end's corners show; inside a
            // field, wider by the radius, so the corners against the field are cut off.
            x: half.inside && !control.mirrored ? -control.metrics.stepperRadius : 0
            y: half.upper ? 0 : -half.height
            width: half.width + (half.inside ? control.metrics.stepperRadius : 0)
            height: half.height * 2
            radius: control.metrics.stepperRadius
            layers: half.layers
            fillOpacity: (half.upper ? control.upPressed : control.downPressed) ? -1 : control.fillOpacity
            opacity: half.layersOpacity
            colors: control.colors
        }

        Glyph {
            anchors.centerIn: parent
            name: half.upper ? "chevronUp" : "chevronDown"
            size: control.metrics.stepperFontSize
            weight: Font.Medium
            color: control.colors[control.chevronColor]
            opacity: control.look.chevronOpacity
        }
    }
}
