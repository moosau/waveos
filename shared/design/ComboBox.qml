pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design

// A combo box: the kit's Combo Box, a text field that can be typed in with a button at
// its end that offers a list. Built on ComboBox with `editable` on, so `model`,
// `editText`, `accepted()` and the keyboard are Qt's. Its four looks are the kit's
// variants, from Tokens.comboBoxLooks: idle, the button held, the field being typed in
// (focused) and disabled. The field is the kit's text field (Tokens.fieldLooks), the
// button a small push button's backing inset in it with a chevron.
//
// The list is a menu, another of the module's controls: give it as `menu` (any Popup)
// and it opens under the field.
T.ComboBox {
    id: control

    property int controlSize: Design.Medium
    property bool dark: Tokens.dark
    property bool windowActive: Tokens.alwaysActive || Window.active
    property bool focusRingVisible: activeFocus && !indicatorPressed
    property T.Popup menu: null
    // Whether the button (not the field) is held.
    property bool indicatorPressed: pressed

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property Metrics metrics: Tokens.metrics(controlSize)
    readonly property string kitState: !enabled ? "disabled" : indicatorPressed ? "buttonClicked"
                                     : focusRingVisible ? "fieldClicked" : "idle"
    readonly property var look: Tokens.comboBoxLooks[kitState]

    editable: true
    popup: menu
    onMenuChanged: {
        if (menu) {
            menu.parent = control;
            menu.x = 0;
            menu.y = Qt.binding(() => control.height + Tokens.popUpMenuSpacing);
        }
    }

    implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset,
                            implicitContentWidth + leftPadding + rightPadding)
    implicitHeight: metrics.globalHeight
    leftPadding: metrics.fieldsInsetLeft
    rightPadding: metrics.comboButtonInset * 2 + metrics.comboButtonWidthButton
    topPadding: 0
    bottomPadding: 0

    font.weight: Tokens.controlLabel.weight
    font.pixelSize: metrics.globalFontSize

    // The rows Qt builds for the model, to read their text (the menu draws its own).
    delegate: T.ItemDelegate {
        required property var model
        required property int index

        text: model[control.textRole] ?? model.modelData ?? ""
    }

    contentItem: T.TextField {
        text: control.editable ? control.editText : control.displayText
        enabled: control.editable
        autoScroll: control.editable
        readOnly: control.down
        inputMethodHints: control.inputMethodHints
        validator: control.validator
        selectByMouse: control.selectTextByMouse
        verticalAlignment: TextInput.AlignVCenter
        font: control.font
        color: control.colors[control.look.text]
        opacity: control.look.textOpacity
        selectionColor: Qt.rgba(control.colors.accent.r, control.colors.accent.g, control.colors.accent.b, 0.25)
        selectedTextColor: color
        cursorDelegate: Rectangle {
            width: Tokens.textFieldLooks.focused.cursorWidth
            height: control.metrics.cursorHeight
            radius: width / 2
            color: control.colors[Tokens.textFieldLooks.focused.cursor]
            visible: control.activeFocus && !control.indicatorPressed
        }
    }

    // The button: inset in the field by the kit's Combo Button inset, its own corners.
    indicator: Item {
        x: control.mirrored ? control.metrics.comboButtonInset
                            : control.width - width - control.metrics.comboButtonInset
        y: control.metrics.comboButtonInset
        width: control.metrics.comboButtonWidthButton
        height: control.height - 2 * control.metrics.comboButtonInset

        Bezel {
            anchors.fill: parent
            radius: control.metrics.comboButtonRadiusButton
            layers: control.look.button
            opacity: control.look.buttonOpacity
            colors: control.colors
        }

        Glyph {
            anchors.centerIn: parent
            name: control.look.chevron
            size: control.metrics.comboButtonFontSizeChevron
            weight: Font.Bold
            color: control.colors[control.look.chevronColor]
            opacity: control.look.chevronOpacity
        }
    }

    background: FieldBezel {
        implicitWidth: 100
        implicitHeight: control.metrics.globalHeight
        look: Tokens.fieldLooks[control.look.field]
        radius: control.metrics.globalRadius
        colors: control.colors
        focusRingVisible: look.focused
    }
}
