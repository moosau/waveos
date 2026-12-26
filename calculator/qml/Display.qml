import QtQuick
import WaveOS.Design

// The top of the calculator: the expression in grey, and under it the number, large and
// light, both at the right. A long number is made smaller until it fits.
// Dragging here moves the window.
Item {
    id: display

    required property Calculator calculator
    // Whether the keypad is the scientific one: Rad is shown when it is on.
    property bool scientific: false
    property bool dark: Tokens.dark

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors

    WindowMover {
        anchors.fill: parent
    }

    // Rad, at the bottom left, while angles are in radians (shown only then).
    Text {
        anchors.left: parent.left
        anchors.bottom: number.bottom
        anchors.bottomMargin: 8
        visible: display.scientific && display.calculator.radians
        text: "Rad"
        font: Tokens.subheadlineRegular
        color: display.colors.labelsVibrantSecondary
    }

    Text {
        id: expression

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: number.top
        horizontalAlignment: Text.AlignRight
        // The start goes when it is too long: the end is what was typed last.
        elide: Text.ElideLeft
        text: display.calculator.expression
        font: Tokens.title2Regular
        color: display.colors.labelsVibrantSecondary
    }

    Text {
        id: number

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 58
        horizontalAlignment: Text.AlignRight
        verticalAlignment: Text.AlignBottom
        text: display.calculator.display
        // A screen reader is told of a Text only when it is asked to be.
        Accessible.role: Accessible.StaticText
        Accessible.name: text
        // Light figures, all of one width, so that the number does not shift as it grows.
        font.pixelSize: 52
        font.weight: Font.Light
        font.features: ({ "tnum": 1 })
        fontSizeMode: Text.HorizontalFit
        minimumPixelSize: 18
        color: display.colors.labelsVibrantPrimary
    }
}
