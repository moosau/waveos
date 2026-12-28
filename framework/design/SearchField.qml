pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design

// A search field: the kit's Search Field, a text field with a magnifying glass before the
// text and, once there is some, a clear button after it. Idle, focused and disabled are the
// kit's variants (Tokens.searchFieldBezelLooks for the backing, Tokens.searchFieldLooks for
// the clear button); its shape and the colours of the glass and text are WaveOS's,
// measured. With `toolbar` set it
// is the kit's Window/Search, on the toolbar's glass (Tokens.toolbarSearchLooks), in the
// toolbar's two sizes, 24 high to Medium and 36 for Large and XL, as ToolbarButton's are. The clear button empties the field and says so with cleared().
T.TextField {
    id: control

    property int controlSize: Design.Medium
    property bool dark: Tokens.dark
    property bool windowActive: Tokens.alwaysActive || Window.active
    property bool focusRingVisible: activeFocus
    property bool toolbar: false
    // The focus ring's colour: the accent, unless an app tints it (Notes draws its search
    // field's ring amber, as macOS does).
    property color focusColor: colors.accent

    // The clear button was clicked (the field is emptied and keeps the keys).
    signal cleared

    // Escape's first step, as macOS search fields have it: a field with text is emptied
    // and keeps the keys, ready to type again. Returns whether it emptied the field; an
    // app's own Keys.onEscapePressed calls this first and, when it returns false, closes
    // its search or gives up the keys itself.
    function clearFirst() {
        if (text.length === 0)
            return false;
        clear();
        cleared();
        return true;
    }

    // T.TextField is not a Control: it has neither of these, which the placeholder and
    // the glyphs are laid out by.
    readonly property bool mirrored: LayoutMirroring.enabled
    readonly property real availableWidth: Math.max(0, width - leftPadding - rightPadding)

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property Metrics metrics: Tokens.metrics(controlSize)
    readonly property string kitState: !enabled ? "disabled" : focusRingVisible ? "focused" : "idle"
    readonly property var toolbarLook: Tokens.toolbarSearchLooks[
        !enabled ? (text ? "valueDisabled" : "placeholderDisabled")
                 : focusRingVisible ? (text ? "typing" : "focused") : (text ? "value" : "placeholder")]
    readonly property var toolbarSize: Tokens.toolbarSearchSizes[controlSize >= Design.Large ? "xl" : "medium"]
    readonly property bool showsClear: text.length > 0
    // The glyphs' room: the kit's box for its search symbols.
    readonly property real glyphRoom: toolbar ? toolbarSize.glyphSize : Tokens.searchGlyphWidth
    readonly property real glyphGap: toolbar ? toolbarSize.spacing : Tokens.searchFieldLooks.idle.textX
                                               - metrics.fieldsInsetLeft - glyphRoom

    // Measured, for the field in a window: the
    // magnifying glass and the text after it sit 2 points nearer the edge than the kit's (the
    // field's inset is 6 at the regular size, as a text field's is); its corners are a text
    // field's, not round ends; the glass is drawn thin in secondaryLabelColor (50%, 55% in Dark), and
    // tertiaryLabelColor (25%) when disabled, the kit's in solid black; the text is labelColor
    // (85%), tertiaryLabelColor disabled, and the placeholder secondaryLabelColor, disabled
    // too, not the kit's vibrant greys.
    // On the toolbar's glass the magnifier and the placeholder are in secondaryLabelColor too
    // (black at 50%, as Notes, Contacts and Music draw it), the glass's stroke thin (1.3).
    readonly property real insetLeft: toolbar ? toolbarSize.padding : Math.min(metrics.fieldsInsetLeft, 6)

    // From the clear button to the field's end.
    readonly property real clearInset: toolbar ? toolbarSize.padding : metrics.fieldsInsetRight

    implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset,
                            contentWidth + leftPadding + rightPadding, toolbar ? toolbarSize.width : 120)
    implicitHeight: toolbar ? toolbarSize.height : metrics.globalHeight
    leftPadding: insetLeft + glyphRoom + glyphGap
    rightPadding: clearInset + (showsClear ? glyphRoom + glyphGap : 0)
    topPadding: 0
    bottomPadding: 0
    verticalAlignment: TextInput.AlignVCenter

    font.weight: Tokens.controlLabel.weight
    font.pixelSize: metrics.globalFontSize
    color: colors[toolbar ? toolbarLook.text || "labelsVibrantPrimary" : enabled ? "labelsPrimary" : "labelsTertiary"]
    selectionColor: colors.textSelection
    selectedTextColor: color
    Accessible.name: placeholderText
    placeholderText: qsTr("Search")
    placeholderTextColor: colors[toolbar && !enabled ? "labelsTertiary" : "labelsSecondary"]

    cursorDelegate: Rectangle {
        width: Tokens.textFieldLooks.focused.cursorWidth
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
    }

    background: Item {
        implicitWidth: control.toolbar ? control.toolbarSize.width : 120
        implicitHeight: control.toolbar ? control.toolbarSize.height : control.metrics.globalHeight

        FieldBezel {
            visible: !control.toolbar
            anchors.fill: parent
            look: Tokens.searchFieldBezelLooks[control.kitState]
            // WaveOS search fields are Liquid Glass capsules.
            radius: height / 2
            colors: control.colors
            focusColor: control.focusColor
            focusRingVisible: control.focusRingVisible && !control.toolbar
        }

        ControlGlass {
            visible: control.toolbar
            anchors.fill: parent
            dark: control.dark
        }

        FocusRing {
            anchors.fill: parent
            visible: control.toolbar && control.toolbarLook.focused
            radius: height / 2
            color: control.focusColor
        }

        Glyph {
            x: control.mirrored ? parent.width - width - (control.leftPadding - control.glyphRoom - control.glyphGap)
                                : control.leftPadding - control.glyphRoom - control.glyphGap
                                  + (control.glyphRoom - width) / 2
            anchors.verticalCenter: parent.verticalCenter
            name: "magnifier"
            size: control.metrics.fieldsFontSizeSearchGlyph
            weight: Font.Normal
            color: control.colors[control.enabled ? "labelsSecondary" : "labelsTertiary"]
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

    // The clear button, after the text.
    T.AbstractButton {
        id: clear
        Accessible.name: qsTr("Clear Search")

        visible: control.showsClear
        enabled: control.enabled
        focusPolicy: Qt.TabFocus
        FocusRing { anchors.fill: parent; visible: clear.visualFocus; radius: clear.height / 2 }
        x: control.mirrored ? control.clearInset : control.width - width - control.clearInset
        width: control.glyphRoom
        height: control.height

        // As macOS does: emptying the field keeps the caret in it, ready to type again.
        onClicked: {
            control.clear();
            control.forceActiveFocus();
            control.cleared();
        }

        contentItem: null
        background: Glyph {
            readonly property var look: Tokens.searchFieldLooks[clear.down ? "clear.clicked" : "clear.idle"]

            Behavior on opacity { NumberAnimation { duration: Motion.instant; easing.type: Motion.outCubic } }

            x: (clear.width - width) / 2
            y: (clear.height - height) / 2
            name: look.clear
            size: control.metrics.fieldsFontSizeSearchGlyph
            color: control.colors[look.clearColor]
            opacity: look.clearOpacity
            // The cross shows the field through it; in Dark the field is a faint wash, so
            // what is under it, the window.
            knockout: control.dark ? control.colors.windowBackground : control.colors.fieldFill
        }
    }
}
