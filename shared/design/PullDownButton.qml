import QtQuick
import QtQuick.Templates as T
import WaveOS.Design

// A pull-down button: the kit's Pulldown Button, a push button's backing with a title and
// one chevron down, that opens a menu of commands (it chooses nothing itself, unlike
// PopUpButton). Its looks are the kit's variants, from Tokens.popUpButtonLooks; with
// `toolbar` set it is the kit's Window/Pull Down Button, on the toolbar's glass, which
// shows an icon (`icon.source`) where the content area's shows its title.
//
// The commands are a menu, another of the module's controls: give it as `menu` (any
// Popup) and a click opens it under the button, as the kit's "Pulldown with Menu" has it.
T.Button {
    id: control

    property int controlSize: Design.Medium
    property bool dark: Tokens.dark
    property bool windowActive: Tokens.alwaysActive || Window.active
    property bool focusRingVisible: visualFocus
    property bool toolbar: false
    property T.Popup menu: null

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property Metrics metrics: Tokens.metrics(controlSize)
    readonly property string kitState: !enabled ? "disabled" : down ? "clicked" : "idle"
    readonly property var look: (toolbar ? Tokens.toolbarButtonLooks : Tokens.popUpButtonLooks)["pullDown." + kitState]
    readonly property var toolbarSize: Tokens.toolbarButtonSizes["pullDown." + (controlSize >= Design.Large ? "xl" : "medium")]
    readonly property real indicatorRoom: toolbar ? toolbarSize.indicatorWidth : metrics.globalHeight
    readonly property real gap: toolbar ? toolbarSize.spacing : Tokens.popUpLabelSpacing

    onMenuChanged: {
        if (menu) {
            menu.parent = control;
            menu.x = 0;
            menu.y = Qt.binding(() => control.height + Tokens.popUpMenuSpacing);
        }
    }
    onClicked: if (menu) menu.open()

    implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset,
                            implicitContentWidth + leftPadding + rightPadding)
    implicitHeight: toolbar ? toolbarSize.height : metrics.globalHeight
    leftPadding: toolbar ? toolbarSize.paddingLeft : metrics.popupInsetLeft
    rightPadding: (toolbar ? toolbarSize.paddingRight : 0) + gap + indicatorRoom
    topPadding: 0
    bottomPadding: 0

    // A title in the toolbar (where the kit shows a symbol) is set as the toolbar's
    // pop-up button sets its label.
    readonly property var toolbarLabel: Tokens.toolbarButtonSizes["popUp." + (controlSize >= Design.Large ? "xl" : "medium")]
    font.weight: toolbar ? toolbarLabel.labelWeight : Tokens.controlLabel.weight
    font.pixelSize: toolbar ? toolbarLabel.labelSize : metrics.globalFontSize
    // The toolbar's icon is as big as the kit sets its symbol.
    icon.width: toolbar ? toolbarSize.labelSize * 1.5 : 16
    icon.height: toolbar ? toolbarSize.labelSize * 1.5 : 16

    contentItem: Item {
        implicitWidth: control.toolbar && control.icon.source.toString() ? icon.width : label.implicitWidth
        implicitHeight: label.implicitHeight

        Text {
            id: label

            visible: !(control.toolbar && control.icon.source.toString())
            anchors.fill: parent
            text: control.text
            font: control.font
            color: control.colors[control.look.label]
            opacity: control.look.labelOpacity
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }

        // In the toolbar's symbol colour: drawn as it comes, it stayed black in Dark.
        SymbolIcon {
            id: icon

            visible: !label.visible
            anchors.verticalCenter: parent.verticalCenter
            source: control.icon.source
            color: control.colors.toolbarSymbol
            width: control.icon.width
            height: control.icon.height
            opacity: control.look.labelOpacity * (control.enabled ? 1 : 0.5)
        }
    }

    indicator: Item {
        x: control.mirrored ? (control.toolbar ? control.toolbarSize.paddingRight : 0)
                            : control.width - width - (control.toolbar ? control.toolbarSize.paddingRight : 0)
        y: 0
        width: control.indicatorRoom
        height: control.height

        Glyph {
            anchors.centerIn: parent
            name: control.look.indicator
            size: control.toolbar ? control.toolbarSize.indicatorSize : control.metrics.disclosureFontSize
            weight: control.toolbar ? control.toolbarSize.indicatorWeight : Font.Bold
            color: control.colors[control.look.indicatorColor]
            opacity: control.look.indicatorOpacity
        }
    }

    background: Item {
        implicitHeight: control.toolbar ? control.toolbarSize.height : control.metrics.globalHeight

        Bezel {
            visible: !control.toolbar
            anchors.fill: parent
            radius: control.metrics.buttonRadius
            layers: control.toolbar ? [] : control.look.bezel
            opacity: control.toolbar ? 0 : control.look.bezelOpacity
            colors: control.colors
        }

        ControlGlass {
            visible: control.toolbar
            anchors.fill: parent
            dark: control.dark
            pressedColor: control.toolbar && control.look.pressed ? control.colors[control.look.pressed] : "transparent"
            pressedOpacity: control.toolbar ? control.look.pressedOpacity : 0
        }

        FocusRing {
            anchors.fill: parent
            visible: control.focusRingVisible
            radius: control.toolbar ? height / 2 : control.metrics.buttonRadius
            color: control.colors.accent
        }
    }
}
