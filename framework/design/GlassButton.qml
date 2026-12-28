import QtQuick
import QtQuick.Templates as T
import WaveOS.Design

// A button of glass over a window's content, as WaveOS's apps have along their tops and
// over their pages: a circle with a symbol (New Event, Back), or a capsule with a word
// (Today, Edit, Done). One among others on a shared piece of glass is Plain; one on a
// sidebar's glass is Flat, a pale capsule behind it while it is held or on.
//
//     GlassButton { glyph: "chevronLeft"; onClicked: back() }
//     GlassButton { symbol: "qrc:/symbols/plus.svg" }
//     GlassButton { text: "Today" }
//     GlassButton { style: GlassButton.Flat; symbol: ...; checked: shown }
T.AbstractButton {
    id: control

    focusPolicy: Qt.TabFocus
    FocusRing {
        anchors.fill: parent
        z: 10
        visible: control.visualFocus
        radius: control.height / 2
    }

    enum Style {
        Glass,
        Plain,
        Flat
    }

    property int style: GlassButton.Glass
    // What is on it: a symbol's picture, one of the kit's glyphs by name, or `text`.
    property url symbol
    property string glyph
    property real symbolSize: style === GlassButton.Flat ? 18 : 17
    // Measured at 2x (Files, Calendar and Music): Back's
    // chevron 8.5 by 14.5 in a stroke of 1.7, Search's glass 16 across in one of 1.5.
    property real glyphSize: 17
    property int glyphWeight: glyph === "magnifier" ? Font.Light : Font.Normal
    property color tint: Tokens.colors.labelsPrimary

    implicitWidth: text !== "" ? Math.max(implicitHeight, label.implicitWidth + 28) : implicitHeight
    implicitHeight: style === GlassButton.Flat ? 30 : 36
    hoverEnabled: true
    font.pixelSize: 13
    scale: down ? 0.96 : 1.0
    Behavior on scale {
        NumberAnimation { duration: Motion.instant; easing.type: Motion.outCubic }
    }

    background: Item {
        LiquidWave {
            anchors.fill: parent
            visible: control.style === GlassButton.Glass
            size: LiquidWave.Small
            radius: height / 2
        }
        // Hover or held (and, flat, on): a calm control wash over the glass, WaveOS's
        // bgControlHover / bgControlActive tokens. Never a heavy fill.
        Rectangle {
            readonly property bool flat: control.style === GlassButton.Flat
            readonly property real strength: control.down ? (Tokens.dark ? 0.18 : 0.14)
                                            : control.hovered ? (Tokens.dark ? 0.13 : 0.08)
                                            : flat && control.checked ? (Tokens.dark ? 0.13 : 0.09)
                                            : 0
            anchors.fill: parent
            visible: control.down || (control.hovered && control.enabled) || (flat && control.checked)
            radius: height / 2
            color: Tokens.dark ? Qt.rgba(1, 1, 1, strength) : Qt.rgba(0, 0, 0, strength)
            Behavior on color { ColorAnimation { duration: Motion.instant; easing.type: Motion.outCubic } }
        }
    }

    contentItem: Item {
        opacity: control.enabled ? 1 : 0.35

        SymbolIcon {
            anchors.centerIn: parent
            visible: control.text === "" && control.symbol.toString() !== ""
            size: control.symbolSize
            source: control.symbol
            color: control.tint
        }
        Glyph {
            anchors.centerIn: parent
            visible: control.text === "" && control.glyph !== ""
            name: control.glyph || "chevronLeft"
            size: control.glyphSize
            weight: control.glyphWeight
            color: control.tint
        }
        Text {
            id: label
            anchors.centerIn: parent
            visible: control.text !== ""
            text: control.text
            font: control.font
            color: control.tint
        }
    }
}
