pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import QtQuick.Templates as T
import WaveOS.Design
import "units.js" as Units

// The top of the calculator in Convert mode: two numbers, each with its unit under it and
// a menu of units (by kind: Length, Temperature…) beside that, and between them the swap
// button and a line. The keys type into one of them, the brighter; the other is it
// converted. A click on the other types into that one instead; the swap button turns the
// units round. Laid out from the design (Convert mode), at half its size.
Item {
    id: convert

    required property Calculator calculator
    required property var prefs
    // The day's exchange rates, for Currency: the units of each currency one dollar is. It
    // is read in `converted`, so that a conversion follows the rates as they come in.
    required property var rates
    property bool dark: Tokens.dark

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    // The operator keys' orange (Key.qml).
    readonly property color orange: "#ff8b00"
    readonly property int kind: prefs.convertKind
    readonly property var units: [prefs.convertTop, prefs.convertBottom]
    readonly property int active: prefs.convertActive
    // The other field: the number typed, converted, to the figures it is shown with. A
    // currency conversion has no figures until its rates have come.
    readonly property real converted: {
        const rates = convert.rates;
        return Units.rounded(Units.convert(kind, units[active], units[1 - active], calculator.value, rates));
    }
    readonly property string convertedText: isNaN(converted) ? "" : calculator.format(converted)

    function setUnit(row, kindIndex, unitIndex) {
        if (kindIndex !== prefs.convertKind) {
            // Another kind: the other field takes another of its units.
            prefs.convertKind = kindIndex;
            const other = unitIndex === 0 ? 1 : 0;
            if (row === 0) {
                prefs.convertTop = unitIndex;
                prefs.convertBottom = other;
            } else {
                prefs.convertBottom = unitIndex;
                prefs.convertTop = other;
            }
        } else if (row === 0) {
            prefs.convertTop = unitIndex;
        } else {
            prefs.convertBottom = unitIndex;
        }
    }
    function swap() {
        const top = prefs.convertTop;
        prefs.convertTop = prefs.convertBottom;
        prefs.convertBottom = top;
    }
    function typeInto(row) {
        if (row === active || convertedText === "")
            return;
        const value = converted;
        prefs.convertActive = row;
        calculator.recall(value);
    }

    WindowMover {
        anchors.fill: parent
    }

    component Field: Item {
        id: field

        required property int row
        readonly property bool typing: field.row === convert.active

        width: convert.width
        height: 56

        Text {
            id: figure
            anchors.left: parent.left
            anchors.right: parent.right
            height: 38
            horizontalAlignment: Text.AlignRight
            verticalAlignment: Text.AlignBottom
            text: field.typing ? convert.calculator.display : convert.convertedText
            font.pixelSize: 34
            font.weight: Font.Light
            font.features: ({ "tnum": 1 })
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 14
            color: field.typing ? convert.colors.labelsVibrantPrimary : convert.colors.labelsVibrantSecondary
        }
        ActionArea {
            label: qsTr("Edit value")
            anchors.fill: figure
            enabled: !field.typing
            onClicked: convert.typeInto(field.row)
        }

        // The unit, and its menu.
        Row {
            anchors.right: parent.right
            y: figure.height + 4
            spacing: 5

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: Units.unit(convert.kind, convert.units[field.row]).short
                font: Tokens.subheadlineRegular
                color: convert.colors.labelsVibrantSecondary
            }
            Rectangle {
                id: unitButton
                anchors.verticalCenter: parent.verticalCenter
                width: 11
                height: 13
                radius: 3
                color: unitTap.pressed || unitMenu.visible ? convert.colors.labelsVibrantTertiary : convert.colors.labelsVibrantQuaternary

                // Up and down chevrons, as a pop-up's.
                Shape {
                    anchors.centerIn: parent
                    width: 5
                    height: 8
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        strokeColor: convert.colors.labelsVibrantPrimary
                        strokeWidth: 1.2
                        fillColor: "transparent"
                        capStyle: ShapePath.RoundCap
                        joinStyle: ShapePath.RoundJoin
                        PathPolyline { path: [Qt.point(0.5, 3), Qt.point(2.5, 1), Qt.point(4.5, 3)] }
                    }
                    ShapePath {
                        strokeColor: convert.colors.labelsVibrantPrimary
                        strokeWidth: 1.2
                        fillColor: "transparent"
                        capStyle: ShapePath.RoundCap
                        joinStyle: ShapePath.RoundJoin
                        PathPolyline { path: [Qt.point(0.5, 5), Qt.point(2.5, 7), Qt.point(4.5, 5)] }
                    }
                }
                ActionArea {
                    label: qsTr("Choose unit")
                    id: unitTap
                    anchors.margins: -4
                    onClicked: unitMenu.popup(unitButton, 0, unitButton.height + 4)
                }

                // The kinds, each with its units.
                // A window of its own: the calculator's is too small to hold it.
                Menu {
                    id: unitMenu
                    popupType: T.Popup.Window

                    Instantiator {
                        model: Units.kinds.length
                        delegate: Menu {
                            id: kindMenu
                            required property int index
                            readonly property int kindIndex: index
                            title: Units.kinds[index].name

                            Instantiator {
                                model: Units.kinds[kindMenu.kindIndex].units.length
                                delegate: MenuItem {
                                    required property int index
                                    text: Units.kinds[kindMenu.kindIndex].units[index].name
                                    checkable: true
                                    checked: convert.kind === kindMenu.kindIndex && convert.units[field.row] === index
                                    onTriggered: {
                                        convert.setUnit(field.row, kindMenu.kindIndex, index);
                                        checked = Qt.binding(() => convert.kind === kindMenu.kindIndex && convert.units[field.row] === index);
                                    }
                                }
                                onObjectAdded: (index, object) => kindMenu.insertItem(index, object)
                                onObjectRemoved: (index, object) => kindMenu.removeItem(object)
                            }
                        }
                        onObjectAdded: (index, object) => unitMenu.insertMenu(index, object)
                        onObjectRemoved: (index, object) => unitMenu.removeMenu(object)
                    }
                }
            }
        }
    }

    Field {
        row: 0
        y: 44
    }

    // The swap button, in the accent's orange, and the line from it to the right.
    Text {
        id: swapButton
        x: -4
        y: 100
        text: "↑↓"
        font.pixelSize: Tokens.title2Regular.pixelSize
        font.letterSpacing: -4
        color: convert.orange
        ActionArea {
            label: qsTr("Swap units")
            anchors.margins: -6
            onClicked: convert.swap()
        }
    }
    Rectangle {
        x: swapButton.x + swapButton.width + 8
        anchors.verticalCenter: swapButton.verticalCenter
        width: parent.width - x
        height: 1
        color: convert.colors.separatorVibrant
    }

    Field {
        row: 1
        y: 120
    }
}
