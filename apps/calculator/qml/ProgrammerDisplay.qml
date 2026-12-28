pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design

// The top of the calculator in Programmer mode: the number at the right with its base
// under its end (₈ or ₁₆; decimal has none), the character it is the code of in a small
// box at the left, a line, and under that ASCII and Unicode (which table the character is
// from), Show or Hide Binary, and the bases 8, 10 and 16. Under those, while shown, the 64
// bits of the number in two rows of eight groups of four, the highest first, numbered at
// 63, 47, 32, 31, 15 and 0; a click on a bit turns it over.
//
// Laid out from the design (its Programmer picture, at 1.71 pixels a point).
Item {
    id: display

    required property Calculator calculator
    required property var prefs
    property bool dark: Tokens.dark

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    // Key.qml's orange, which a chosen segment takes.
    readonly property color orange: "#ff8b00"
    readonly property bool binaryShown: prefs.binaryShown
    readonly property string character: calculator.character(prefs.unicode)
    // Where the line is, under the number.
    readonly property real lineY: 124

    WindowMover {
        anchors.fill: parent
    }

    // A row of buttons on one grey backing, the chosen one orange: the kit's segmented
    // control in Calculator's colours (the kit's chosen segment is the accent).
    component Segments: Rectangle {
        id: segments

        property var model: []
        property int current: -1
        property real segmentWidth: 44
        signal activated(int index)

        width: model.length * segmentWidth
        height: 21
        radius: 6
        color: Qt.rgba(display.colors.controlFill.r, display.colors.controlFill.g, display.colors.controlFill.b,
                       display.dark ? 0.1 : 0.06)

        Row {
            Repeater {
                model: segments.model

                Item {
                    id: segment

                    required property int index
                    required property string modelData
                    readonly property bool chosen: index === segments.current

                    width: segments.segmentWidth
                    height: segments.height

                    Rectangle {
                        anchors.fill: parent
                        radius: segments.radius
                        visible: segment.chosen || tap.pressed
                        color: segment.chosen ? display.orange
                             : Qt.rgba(display.colors.controlFill.r, display.colors.controlFill.g, display.colors.controlFill.b, 0.1)
                    }
                    // Between two that are not chosen.
                    Rectangle {
                        x: -0.5
                        anchors.verticalCenter: parent.verticalCenter
                        width: 1
                        height: 12
                        visible: segment.index > 0 && !segment.chosen && segment.index - 1 !== segments.current
                        color: display.colors.separatorVibrant
                    }
                    Text {
                        anchors.centerIn: parent
                        text: segment.modelData
                        font.pixelSize: WindowMetrics.body
                        font.weight: Font.Medium
                        color: segment.chosen ? display.colors.labelsWhite : display.colors.labelsVibrantPrimary
                    }
                    ActionArea {
                        label: segment.modelData
                        id: tap
                        onClicked: segments.activated(segment.index)
                    }
                }
            }
        }
    }

    Text {
        id: expression

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: number.top
        anchors.bottomMargin: 2
        horizontalAlignment: Text.AlignRight
        elide: Text.ElideLeft
        text: display.calculator.expression
        font: Tokens.title2Regular
        color: display.colors.labelsVibrantSecondary
    }

    // The character, in its box.
    Rectangle {
        x: 0
        y: display.lineY - 31
        width: 17
        height: 17
        radius: 3
        visible: display.character !== ""
        color: Qt.rgba(display.colors.controlFill.r, display.colors.controlFill.g, display.colors.controlFill.b,
                       display.dark ? 0.14 : 0.08)

        Text {
            anchors.centerIn: parent
            text: display.character
            font.pixelSize: Tokens.calloutRegular.pixelSize
            color: display.colors.labelsVibrantPrimary
        }
    }

    Text {
        id: number

        anchors.left: parent.left
        anchors.leftMargin: 24
        anchors.right: subscript.left
        y: display.lineY - 14 - height
        height: 44
        horizontalAlignment: Text.AlignRight
        verticalAlignment: Text.AlignBottom
        text: display.calculator.display
        font.pixelSize: 38
        font.weight: Font.Light
        font.features: ({ "tnum": 1 })
        fontSizeMode: Text.HorizontalFit
        minimumPixelSize: 14
        color: display.colors.labelsVibrantPrimary
    }
    // The base, at the foot of the number.
    Text {
        id: subscript

        anchors.right: parent.right
        anchors.baseline: number.baseline
        anchors.baselineOffset: 3
        text: display.calculator.base === 10 ? "" : String(display.calculator.base)
        font.pixelSize: Tokens.calloutRegular.pixelSize
        font.weight: Font.Medium
        color: display.colors.labelsVibrantPrimary
    }

    Rectangle {
        y: display.lineY
        width: parent.width
        height: 1
        color: display.colors.separatorVibrant
    }

    Segments {
        y: display.lineY + 5
        model: ["ASCII", "Unicode"]
        segmentWidth: 66
        current: display.prefs.unicode ? 1 : 0
        onActivated: index => display.prefs.unicode = index === 1
    }

    // Show or Hide Binary: a single button on the same grey.
    Rectangle {
        id: binaryButton

        anchors.horizontalCenter: parent.horizontalCenter
        y: display.lineY + 5
        width: 87
        height: 21
        radius: 6
        color: Qt.rgba(display.colors.controlFill.r, display.colors.controlFill.g, display.colors.controlFill.b,
                       (display.dark ? 0.1 : 0.06) + (binaryTap.pressed ? 0.1 : 0))

        Text {
            anchors.centerIn: parent
            text: display.binaryShown ? "Hide Binary" : "Show Binary"
            font.pixelSize: WindowMetrics.body
            font.weight: Font.Medium
            color: display.colors.labelsVibrantPrimary
        }
        ActionArea {
            label: qsTr("Toggle binary display")
            id: binaryTap
            onClicked: display.prefs.binaryShown = !display.prefs.binaryShown
        }
    }

    Segments {
        anchors.right: parent.right
        y: display.lineY + 5
        model: ["8", "10", "16"]
        segmentWidth: 33
        current: [8, 10, 16].indexOf(display.calculator.base)
        onActivated: index => {
            display.calculator.setBase([8, 10, 16][index]);
            display.prefs.base = display.calculator.base;
        }
    }

    // The bits: two rows of 32, each eight groups of four spread across the width.
    Column {
        y: display.lineY + 37
        width: parent.width
        spacing: 12
        visible: display.binaryShown

        Repeater {
            model: 2

            Item {
                id: bitRow

                required property int index
                // The highest bit of the row.
                readonly property int highest: 63 - 32 * index
                readonly property real groupPitch: (width - groupWidth) / 7
                readonly property real groupWidth: 4 * 8.4

                width: parent.width
                height: 24

                Repeater {
                    model: 32

                    Text {
                        id: bitText

                        required property int index
                        // Bit number, 0 the lowest.
                        readonly property int place: bitRow.highest - index

                        x: Math.floor(index / 4) * bitRow.groupPitch + (index % 4) * 8.4
                        width: 8.4
                        horizontalAlignment: Text.AlignHCenter
                        text: display.calculator.bits[63 - place]
                        font.pixelSize: Tokens.calloutRegular.pixelSize
                        font.features: ({ "tnum": 1 })
                        color: bitTap.containsMouse ? display.orange : display.colors.labelsVibrantSecondary

                        MouseArea {
                            id: bitTap
                            anchors.fill: parent
                            anchors.topMargin: -3
                            anchors.bottomMargin: -3
                            hoverEnabled: true
                            onClicked: display.calculator.toggleBit(bitText.place)
                        }
                    }
                }

                // The numbers of the first bit of the row, of its middle, and of its last.
                Repeater {
                    model: 3

                    Text {
                        required property int index

                        x: index === 0 ? 0 : index === 1 ? 4 * bitRow.groupPitch : bitRow.width - width
                        y: 14
                        text: String(index === 0 ? bitRow.highest : index === 1 ? bitRow.highest - 16 : bitRow.highest - 31)
                        font.pixelSize: 9
                        color: display.colors.labelsVibrantSecondary
                    }
                }
            }
        }
    }
}
