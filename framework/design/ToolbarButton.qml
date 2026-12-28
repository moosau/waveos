import QtQuick
import QtQuick.Templates as T
import WaveOS.Design

// A toolbar button: the kit's Window / Button, a symbol on a capsule of Small Liquid
// Glass, or, inside a ToolbarGroup, one of the group's _Buttons, with no glass of its own
// and a grey pill when it is the chosen one (checked). Its looks (idle, pressed,
// disabled) are the kit's, at its two sizes: Medium (a 24-point bar) for the Mini, Small
// and Medium control sizes, XL (36 points) for Large and XL.
//
// The symbol is the button's icon.source, drawn in the kit's colour for the state (WaveOS
// draws its own symbols), or one of the design system's drawn symbols named by `glyph` (Back and
// Forward's chevronLeft and chevronRight), drawn at `glyphSize` in a regular stroke as WaveOS
// draws them; a button with only text shows the text.
T.ToolButton {
    id: control

    focusPolicy: Qt.TabFocus
    FocusRing {
        anchors.fill: parent
        z: 10
        visible: control.visualFocus
        radius: control.height / 2
    }

    property int controlSize: Design.Medium
    property bool dark: Tokens.dark
    // Whether it is one of a ToolbarGroup's buttons: the group's own row says so.
    property bool grouped: parent ? parent.groupsToolbarButtons === true : false
    // A Glyph name to draw instead of icon.source, its point size and its weight.
    property string glyph: ""
    property real glyphSize: look.symbolFont.size
    property int glyphWeight: Font.Normal
    hoverEnabled: true

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property string kitSize: controlSize >= Design.Large ? "xl" : "medium"
    readonly property var look: grouped
        ? Tokens.windowLooks.groupButtons[kitSize + "." + (!enabled ? "disabled" : checked || down ? "selected" : "idle")]
        : Tokens.windowLooks.toolbarButtons[kitSize + "." + (!enabled ? "disabled" : down ? "clicked" : "idle")]
    // A symbol's square at its type's size is about one and a half times the size.
    readonly property real symbolSize: Math.round(look.symbolFont.size * 1.5)

    function tint(pair) {
        const c = colors[pair[0]];
        return Qt.rgba(c.r, c.g, c.b, c.a * pair[1]);
    }

    implicitWidth: Math.max(look.width, implicitContentWidth + leftPadding + rightPadding)
    implicitHeight: look.height
    topPadding: look.padding[0]
    rightPadding: look.padding[1]
    bottomPadding: look.padding[2]
    leftPadding: look.padding[3]

    font.pixelSize: Tokens.controlLabel.pixelSize
    font.weight: look.symbolFont.weight

    contentItem: Item {
        implicitWidth: control.glyph !== "" || control.icon.source.toString() !== "" ? control.symbolSize : label.implicitWidth
        implicitHeight: control.symbolSize

        SymbolIcon {
            anchors.centerIn: parent
            width: control.symbolSize
            height: control.symbolSize
            visible: control.glyph === ""
            source: control.icon.source
            color: control.tint(control.look.symbol)
        }
        Glyph {
            anchors.centerIn: parent
            visible: control.glyph !== ""
            name: control.glyph
            size: control.glyphSize
            weight: control.glyphWeight
            color: control.tint(control.look.symbol)
        }
        Text {
            id: label

            anchors.centerIn: parent
            visible: control.glyph === "" && control.icon.source.toString() === ""
            text: control.text
            font: control.font
            color: control.tint(control.look.symbol)
        }
    }

    background: Item {
        LiquidWave {
            anchors.fill: parent
            visible: !control.grouped
            size: LiquidWave.Small
            dark: control.dark
        }
        // In a group of the larger size the pill is 32 wide on a button of 30 (Files's views).
        Rectangle {
            anchors.fill: parent
            anchors.leftMargin: control.grouped && control.kitSize === "xl" ? -1 : 0
            anchors.rightMargin: anchors.leftMargin
            radius: height / 2
            visible: control.look.fill !== null || (control.hovered && control.enabled)
            color: control.look.fill ? control.tint(control.look.fill)
                 : control.colors.controlFill
            opacity: control.look.fill ? 1
                   : control.down ? (Tokens.dark ? 0.16 : 0.14)
                   : (Tokens.dark ? 0.13 : 0.08)
            Behavior on opacity { NumberAnimation { duration: Motion.instant; easing.type: Motion.outCubic } }
            Behavior on color { ColorAnimation { duration: Motion.instant; easing.type: Motion.outCubic } }
        }
    }
}
