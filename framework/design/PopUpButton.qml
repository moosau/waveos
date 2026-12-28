pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design

// A pop-up button: the kit's Pop-Up Button, a push button's backing with the chosen item
// and a double chevron, for choosing one of a list. Built on ComboBox, so `model`,
// `currentIndex`, `currentText`, `textRole` and the keyboard are Qt's. Its looks (idle,
// pressed, disabled) are the kit's variants, from Tokens.popUpButtonLooks; with
// `toolbar` set it is the kit's Window/Pop-Up Button, on the toolbar's glass, from
// Tokens.toolbarButtonLooks, in the toolbar's two sizes (XL, and Medium for the rest).
// With `form` set it is the one inside a form's row, as Settings has it in every
// row (Tokens.popUpFormLooks): no backing, the value, then the double chevron on a small
// round disc at the end; the whole of it can be clicked. A pop-up standing on its own keeps
// the backing.
//
// The list itself is a menu, another of the module's controls: give it as `menu` (any
// Popup). A Menu opens over the button as WaveOS opens a pop-up button's, the chosen item
// (the one checked, or else the one at `currentIndex`) lying exactly over the button's
// label and the menu reaching at least to the button's end; it appears and goes at once.
// Any other Popup, and the toolbar's version, open under the button, as the kit's "Pop-Up
// with Menu" has it. The button keeps its resting look while its menu is open, as the kit
// draws it.
T.ComboBox {
    id: control

    property int controlSize: Design.Medium
    property bool dark: Tokens.dark
    property bool windowActive: Tokens.alwaysActive || Window.active
    property bool focusRingVisible: visualFocus
    // The window's toolbar version, on glass.
    property bool toolbar: false
    // The borderless one inside a form's row (see above).
    property bool form: false
    // The menu that opens: over the button, its chosen item on the label (see above).
    property T.Popup menu: null
    // Held: the kit's "Clicked" look. Settable, so the gallery can show it.
    property bool held: pressed

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property Metrics metrics: Tokens.metrics(controlSize)
    readonly property string kitState: !enabled ? "disabled" : held ? "clicked" : "idle"
    readonly property var look: (toolbar ? Tokens.toolbarButtonLooks : Tokens.popUpButtonLooks)["popUp." + kitState]
    // The toolbar's measurements: the kit draws its toolbar controls at Medium and XL.
    readonly property var toolbarSize: Tokens.toolbarButtonSizes["popUp." + (controlSize >= Design.Large ? "xl" : "medium")]
    readonly property var formLook: Tokens.popUpFormLooks
    readonly property real indicatorRoom: toolbar ? toolbarSize.indicatorWidth
                                        : form ? formLook.discSize + formLook.discInset
                                        : metrics.globalHeight
    readonly property real gap: toolbar ? toolbarSize.spacing : form ? formLook.labelSpacing : Tokens.popUpLabelSpacing
    // Measured: the backing is a push button's
    // grey, black, or white in Dark, at 7.6% and 16.6% while held (the kit has 5% and 15%);
    // the double chevron is 0.87 of the kit's size and lighter (semibold, not bold), its
    // centre 1.75 points nearer the label than the middle of its square.
    readonly property real fillOpacity: held ? (Tokens.dark ? 0.16 : 0.14) : (Tokens.dark ? 0.085 : 0.055)

    popup: menu
    // Keep the signal lifetime tied to the actual popup, even when a loaded
    // Settings pane replaces the menu during construction.
    property T.Popup connectedMenu: null
    function prepareMenu() {
        if (control.itemAligned)
            control.alignMenu();
    }
    onMenuChanged: {
        if (connectedMenu)
            connectedMenu.aboutToShow.disconnect(control.prepareMenu);
        connectedMenu = menu;
        if (menu) {
            menu.aboutToShow.connect(control.prepareMenu);
            menu.parent = control;
            menu.x = 0;
            menu.y = Qt.binding(() => control.height + Tokens.popUpMenuSpacing);
        }
    }

    // Whether the menu is laid over the button rather than under it: a Menu of rows, off
    // the toolbar (the toolbar's menus drop down, as WaveOS's do).
    readonly property bool itemAligned: !toolbar && menu !== null && menu.itemAt !== undefined

    // Lays the menu over the button just before it shows, so that the chosen row's label
    // is where the button's label is: the same start, the same middle. The rows above it
    // are added up by their heights rather than read from where the list put them, since
    // a closed menu's list has laid nothing out.
    function alignMenu() {
        const m = control.menu;
        let chosen = -1;
        let rows = [];
        for (let i = 0; i < m.count; ++i) {
            const item = m.itemAt(i);
            if (item instanceof T.MenuItem) {
                if (chosen < 0 && item.checked) {
                    chosen = i;
                }
                rows.push(i);
            }
        }
        if (chosen < 0) {
            chosen = rows[Math.max(0, Math.min(control.currentIndex, rows.length - 1))] ?? 0;
        }
        let above = 0;
        for (let i = 0; i < chosen; ++i) {
            const item = m.itemAt(i);
            if (item && item.visible !== false) {
                above += item.height;
            }
        }
        const row = m.itemAt(chosen);
        const rowHeight = row ? row.height : 0;
        const labelStart = m.leftPadding + (row ? row.leftPadding : 0);
        m.enter = null;
        m.exit = null;
        m.y = Math.round(control.height / 2 - (m.topPadding + above + rowHeight / 2));
        m.x = control.mirrored ? 0 : Math.round(control.leftPadding - labelStart);
        m.width = Qt.binding(() => Math.max(m.implicitWidth, control.width - m.x));
        if (control.mirrored) {
            m.x = control.width - m.width;
        }
    }

    implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset,
                            implicitContentWidth + leftPadding + rightPadding)
    implicitHeight: toolbar ? toolbarSize.height : metrics.globalHeight
    leftPadding: toolbar ? toolbarSize.paddingLeft : form ? 0 : metrics.popupInsetLeft
    rightPadding: (toolbar ? toolbarSize.paddingRight : 0) + gap + indicatorRoom
    topPadding: 0
    bottomPadding: 0

    font.weight: toolbar ? toolbarSize.labelWeight : Tokens.controlLabel.weight
    font.pixelSize: toolbar ? toolbarSize.labelSize : metrics.globalFontSize

    // The rows Qt builds for the model, to read their text (the menu draws its own).
    delegate: T.ItemDelegate {
        required property var model
        required property int index

        text: model[control.textRole] ?? model.modelData ?? ""
    }

    contentItem: Text {
        text: control.displayText
        font: control.font
        color: control.colors[control.form ? control.formLook.label : control.look.label]
        opacity: control.form ? (control.enabled ? 1 : control.formLook.disabledOpacity) : control.look.labelOpacity
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }

    // The double chevron, centred in a square as tall as the button (in the toolbar, in
    // the kit's narrower room for it).
    indicator: Item {
        x: control.mirrored ? (control.toolbar ? control.toolbarSize.paddingRight : 0)
                            : control.width - width - (control.toolbar ? control.toolbarSize.paddingRight : 0)
        y: 0
        width: control.indicatorRoom
        height: control.height

        // In a form's row: the disc, its far edge in from the button's end.
        Rectangle {
            id: disc

            visible: control.form
            x: control.mirrored ? control.formLook.discInset : parent.width - width - control.formLook.discInset
            anchors.verticalCenter: parent.verticalCenter
            width: control.formLook.discSize
            height: width
            radius: width / 2
            readonly property var tint: control.held ? control.formLook.discHeld : control.formLook.disc
            color: {
                const c = control.colors[tint[0]];
                return Qt.rgba(c.r, c.g, c.b, c.a * tint[1]);
            }
            opacity: control.enabled ? 1 : control.formLook.discDisabledOpacity

            Glyph {
                anchors.centerIn: parent
                name: control.formLook.indicator
                // As tall as measured with its stroke: the symbol's box is 0.92 of the
                // point size, and its semibold stroke 0.15 more.
                size: control.formLook.indicatorHeight / 1.07
                weight: Font.DemiBold
                color: control.colors[control.formLook.indicatorColor]
                opacity: control.enabled ? 1 : control.formLook.disabledOpacity / control.formLook.discDisabledOpacity
            }
        }

        Glyph {
            visible: !control.form
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: control.toolbar ? 0 : control.mirrored ? 1.75 : -1.75
            name: control.look.indicator
            size: control.toolbar ? control.toolbarSize.indicatorSize : control.metrics.popupFontSizeChevron * 0.87
            weight: control.toolbar ? control.toolbarSize.indicatorWeight : Font.DemiBold
            color: control.colors[control.look.indicatorColor]
            opacity: control.look.indicatorOpacity
        }
    }

    background: Item {
        implicitHeight: control.toolbar ? control.toolbarSize.height : control.metrics.globalHeight

        Bezel {
            visible: !control.toolbar && !control.form
            anchors.fill: parent
            radius: control.metrics.buttonRadius
            layers: control.toolbar ? [] : control.look.bezel
            fillOpacity: control.fillOpacity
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
