import QtQuick
import QtQuick.Templates as T
import WaveOS.Design

// A push button: the kit's Push Button, in any of its seven styles and five sizes. What
// it looks like in each state (idle, pressed, disabled; on or off when it is checkable;
// in the window in use or another) is read from Tokens.pushButtonLooks, which is the
// kit's own variants. The kit gives a push button no look of its own under the pointer,
// as WaveOS does not, so hovering changes nothing.
T.Button {
    id: control

    // The kit's styles.
    enum Style {
        // Bordered Neutral: the ordinary button.
        Neutral,
        // Bordered Colored: filled with the accent.
        Colored,
        // Bordered Secondary: a wash of the accent behind accent-coloured text.
        Secondary,
        // Bordered Destructive: a wash of red behind red text.
        Destructive,
        // Default / Preferred: the button Return presses. Filled with the accent like
        // Colored, but only in the window in use.
        Preferred,
        // Borderless: accent-coloured text alone.
        Borderless,
        // Borderless (Bezel shows On): text alone until it is checked, then filled.
        BorderlessBezel
    }

    property int style: PushButton.Neutral
    property int controlSize: Design.Medium
    // The appearance and window it is drawn for: the system's and its own window's
    // unless set. A control in a window that is not in use is drawn grey, as the kit's
    // "Active Window = False" variants are.
    property bool dark: Tokens.dark
    property bool windowActive: Tokens.alwaysActive || Window.active
    hoverEnabled: true
    // Whether the focus ring shows: when the keyboard brought the focus here.
    property bool focusRingVisible: visualFocus

    // A symbol before the text, or alone, in the label's colour: one of Glyph's names
    // ("chevronLeft" makes a Borderless button WaveOS's Back), or else icon.source, any
    // image, drawn in one colour (SymbolIcon). `display` is Qt's: IconOnly drops the text,
    // TextOnly the symbol. A button with no text shows the symbol alone.
    property string glyph

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property Metrics metrics: Tokens.metrics(controlSize)
    readonly property var look: {
        // The keys of Tokens.pushButtonLooks, in the order of the Style enum.
        const styles = ["neutral", "colored", "secondary", "destructive", "preferred",
                        "borderless", "borderlessBezel"];
        const kitState = !enabled ? "disabled" : down ? "clicked" : "idle";
        return Tokens.pushButtonLooks[[styles[style], checked ? "on" : "off", kitState,
                                       windowActive ? "active" : "inactive"].join(".")];
    }
    // WaveOS control fills: 5.5% at rest (8.5% in Dark), 9% hover (13% in Dark), and 14%
    // (16% in Dark) while pressed; disabled, the look's half fades it further.
    readonly property real fillOpacity: style !== PushButton.Neutral && style !== PushButton.Preferred ? -1
                                        : down ? (Tokens.dark ? 0.16 : 0.14)
                                        : hovered ? (Tokens.dark ? 0.13 : 0.09)
                                        : (Tokens.dark ? 0.085 : 0.055)
    // WaveOS draws the label in the plain label colours, labelColor (85%) and, disabled,
    // tertiaryLabelColor (25%), not the kit's vibrant greys: measured as above.
    readonly property string labelColor: style === PushButton.Neutral
                                         ? (!enabled ? "cfDisabledText" : "cfText")
                                         : ({ "labelsVibrantPrimary": "labelsPrimary",
                                              "labelsVibrantTertiary": "labelsTertiary" })[look.label] ?? look.label

    implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset,
                            implicitContentWidth + leftPadding + rightPadding)
    implicitHeight: metrics.globalHeight
    leftPadding: metrics.buttonPaddingHorizontal
    rightPadding: metrics.buttonPaddingHorizontal
    topPadding: 0
    bottomPadding: 0

    font.weight: Tokens.controlLabel.weight
    font.letterSpacing: Tokens.controlLabel.letterSpacing
    font.pixelSize: metrics.globalFontSize

    readonly property bool showsSymbol: (glyph !== "" || icon.source.toString() !== "")
                                        && display !== T.AbstractButton.TextOnly
    readonly property bool showsText: text !== "" && display !== T.AbstractButton.IconOnly
    // An image symbol's square, unless icon.width and icon.height say otherwise.
    readonly property real symbolSize: Math.round(font.pixelSize * 1.25)

    spacing: Math.round(font.pixelSize * 0.3)
    // A restrained WaveOS press: a 2% depression, never a bounce.
    scale: down ? 0.98 : 1.0
    Behavior on scale {
        NumberAnimation { duration: Motion.instant; easing.type: Motion.outCubic }
    }

    contentItem: Item {
        id: content

        readonly property real symbolWidth: !control.showsSymbol ? 0
                                            : control.glyph !== "" ? glyphItem.implicitWidth : image.width
        readonly property real gap: control.showsSymbol && control.showsText ? control.spacing : 0
        // What is drawn, centred: as wide as it wants, or as the button allows.
        readonly property real used: Math.min(implicitWidth, width)
        readonly property real start: (width - used) / 2

        implicitWidth: symbolWidth + gap + (control.showsText ? label.implicitWidth : 0)
        implicitHeight: Math.max(label.implicitHeight, control.showsSymbol ? image.height : 0)
        opacity: control.look.labelOpacity

        Glyph {
            id: glyphItem

            x: content.start
            anchors.verticalCenter: parent.verticalCenter
            visible: control.showsSymbol && control.glyph !== ""
            name: control.glyph
            size: control.font.pixelSize
            weight: Font.DemiBold
            color: control.colors[control.labelColor]
        }
        SymbolIcon {
            id: image

            x: content.start
            anchors.verticalCenter: parent.verticalCenter
            visible: control.showsSymbol && control.glyph === ""
            width: control.icon.width > 0 ? control.icon.width : control.symbolSize
            height: control.icon.height > 0 ? control.icon.height : control.symbolSize
            source: control.icon.source
            color: control.colors[control.labelColor]
        }
        Text {
            id: label

            x: content.start + content.symbolWidth + content.gap
            width: Math.max(0, content.used - content.symbolWidth - content.gap)
            height: parent.height
            visible: control.showsText
            text: control.text
            font: control.font
            color: control.colors[control.labelColor]
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }
    }

    background: Item {
        implicitHeight: control.metrics.globalHeight

        Bezel {
            anchors.fill: parent
            // Neutral buttons take Cutefish's filled alternate-background recipe.
            radius: control.style === PushButton.Neutral ? Tokens.cfMediumRadius
                                                         : control.metrics.buttonRadius
            layers: control.style === PushButton.Neutral
                    ? [[!control.enabled ? "cfButtonBackground"
                        : control.down ? "cfButtonBackgroundPressed"
                        : control.hovered ? "cfButtonBackgroundHovered"
                        : "cfButtonBackground", 1]]
                    : control.look.bezel
            fillOpacity: control.style === PushButton.Neutral ? 1 : control.fillOpacity
            opacity: control.style === PushButton.Neutral
                     ? (control.enabled ? 1 : 0.45)
                     : control.look.bezelOpacity
            colors: control.colors
        }

        FocusRing {
            anchors.fill: parent
            visible: control.focusRingVisible
            radius: control.style === PushButton.Neutral ? Tokens.cfMediumRadius
                                                         : control.metrics.buttonRadius
            color: control.style === PushButton.Neutral ? control.colors.cfButtonFocusRing
                                                        : control.colors.accent
        }
    }
}
