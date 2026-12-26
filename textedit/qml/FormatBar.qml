pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Dialogs
import WaveOS.Design
import WaveOSTextEdit

// The format bar under the title, in this order: bold, italic, underline and
// strikethrough; the text's colour and background; the font's family and typeface, its size;
// the paragraph's alignment, its list and its line spacing. Every control shows the
// selection's formatting (DocumentHandler) and changes it.
Row {
    id: bar

    required property DocumentHandler handler
    property bool dark: Tokens.dark
    // The text view takes the keys back after a control is used.
    signal done()

    spacing: Look.formatSpacing

    // The room between two groups of controls: the bar's spacing on each side of it, and
    // what is left of the room between them (never nothing: a Row leaves out an item with no
    // width, spacing and all).
    component GroupGap: Item {
        width: Look.formatGroupSpacing - 2 * Look.formatSpacing
        height: 1
    }

    // ---- the text's style ----------------------------------------------------------

    SegmentedControl {
        id: styleControl

        anchors.verticalCenter: parent.verticalCenter
        width: 4 * Look.styleSegmentWidth
        controlSize: Design.Small
        focusPolicy: Qt.NoFocus
        dark: bar.dark
        multiSelection: true
        model: [
            { text: "B", bold: true },
            { text: "I", italic: true },
            { text: "U", underline: true },
            { symbol: "qrc:/icons/strikethrough.svg" }
        ]
        Binding {
            target: styleControl
            property: "selection"
            value: [bar.handler.bold ? 0 : -1, bar.handler.italic ? 1 : -1, bar.handler.underline ? 2 : -1,
                    bar.handler.strikeOut ? 3 : -1].filter(i => i >= 0)
        }
        onActivated: (index) => {
            if (index === 0)
                bar.handler.setBold(!bar.handler.bold);
            else if (index === 1)
                bar.handler.setItalic(!bar.handler.italic);
            else if (index === 2)
                bar.handler.setUnderline(!bar.handler.underline);
            else
                bar.handler.setStrikeOut(!bar.handler.strikeOut);
            bar.done();
        }
    }

    // A group's end: twice the room.
    GroupGap {}

    // ---- colours -------------------------------------------------------------------

    Row {
        anchors.verticalCenter: parent.verticalCenter
        spacing: Look.wellSpacing

        FormatColorWell {
            id: textWell

            dark: bar.dark
            color: bar.handler.textColor.valid ? bar.handler.textColor : (bar.dark ? Tokens.darkColors.graysWhite : Tokens.lightColors.graysBlack)
            onClicked: {
                textColorDialog.selectedColor = color;
                textColorDialog.open();
            }
            ToolTip { text: "Text color"; visible: textWell.hovered }
        }
        FormatColorWell {
            id: backgroundWell

            dark: bar.dark
            none: bar.handler.backgroundColor.a === 0
            color: bar.handler.backgroundColor
            onClicked: backgroundMenu.popup(backgroundWell, 0, backgroundWell.height + Tokens.popUpMenuSpacing)
            ToolTip { text: "Background color"; visible: backgroundWell.hovered }

            Menu {
                id: backgroundMenu

                controlSize: Design.Small
                dark: bar.dark
                MenuItem {
                    text: "No Background Color"
                    checkable: true
                    checked: backgroundWell.none
                    onTriggered: {
                        bar.handler.setBackgroundColor("transparent");
                        bar.done();
                    }
                }
                MenuSeparator {}
                MenuItem {
                    text: "Other Color…"
                    onTriggered: {
                        backgroundColorDialog.selectedColor = backgroundWell.none ? "#ffff00" : backgroundWell.color;
                        backgroundColorDialog.open();
                    }
                }
            }
        }
    }

    // ---- the font ------------------------------------------------------------------

    PopUpButton {
        id: familyPopUp

        anchors.verticalCenter: parent.verticalCenter
        width: Look.fontPopUpWidth
        controlSize: Design.Small
        focusPolicy: Qt.NoFocus
        dark: bar.dark
        // Room for "Helvetica" whole, its name 7 in, as TextEdit shows it.
        leftPadding: 7
        rightPadding: 16
        model: [bar.handler.fontFamily]
        displayText: bar.handler.fontFamily
        menu: Menu {
            id: familyMenu

            controlSize: Design.Small
            dark: bar.dark
            Instantiator {
                model: bar.handler.families
                delegate: MenuItem {
                    required property string modelData
                    text: modelData
                    checkable: true
                    checked: modelData === bar.handler.fontFamily
                    onTriggered: {
                        bar.handler.setFontFamily(modelData);
                        bar.done();
                    }
                }
                onObjectAdded: (index, object) => familyMenu.insertItem(index, object)
                onObjectRemoved: (index, object) => familyMenu.removeItem(object)
            }
        }
    }

    PopUpButton {
        id: typefacePopUp

        anchors.verticalCenter: parent.verticalCenter
        width: Look.typefacePopUpWidth
        controlSize: Design.Small
        focusPolicy: Qt.NoFocus
        dark: bar.dark
        rightPadding: 16
        model: [bar.handler.typeface]
        displayText: bar.handler.typeface
        menu: Menu {
            id: typefaceMenu

            controlSize: Design.Small
            dark: bar.dark
            Instantiator {
                model: bar.handler.typefaces
                delegate: MenuItem {
                    required property string modelData
                    text: modelData
                    checkable: true
                    checked: modelData === bar.handler.typeface
                    onTriggered: {
                        bar.handler.setTypeface(modelData);
                        bar.done();
                    }
                }
                onObjectAdded: (index, object) => typefaceMenu.insertItem(index, object)
                onObjectRemoved: (index, object) => typefaceMenu.removeItem(object)
            }
        }
    }

    ComboBox {
        id: sizeBox

        anchors.verticalCenter: parent.verticalCenter
        width: Look.sizeComboWidth
        controlSize: Design.Small
        dark: bar.dark
        leftPadding: 5
        model: Look.fontSizes
        validator: IntValidator { bottom: 1; top: 999 }
        onAccepted: {
            bar.handler.setFontSize(parseInt(editText));
            bar.done();
        }
        Binding {
            target: sizeBox
            property: "editText"
            value: String(bar.handler.fontSize)
            when: !sizeBox.activeFocus
        }
        menu: Menu {
            id: sizeMenu

            controlSize: Design.Small
            dark: bar.dark
            Instantiator {
                model: Look.fontSizes
                delegate: MenuItem {
                    required property int modelData
                    text: String(modelData)
                    checkable: true
                    checked: modelData === bar.handler.fontSize
                    onTriggered: {
                        bar.handler.setFontSize(modelData);
                        bar.done();
                    }
                }
                onObjectAdded: (index, object) => sizeMenu.insertItem(index, object)
                onObjectRemoved: (index, object) => sizeMenu.removeItem(object)
            }
        }
    }

    // A group's end: twice the room.
    GroupGap {}

    // ---- the paragraph ---------------------------------------------------------

    SegmentedControl {
        id: alignControl

        anchors.verticalCenter: parent.verticalCenter
        width: 4 * Look.alignSegmentWidth
        controlSize: Design.Small
        focusPolicy: Qt.NoFocus
        dark: bar.dark
        model: [
            { symbol: "qrc:/icons/align-left.svg" },
            { symbol: "qrc:/icons/align-center.svg" },
            { symbol: "qrc:/icons/align-right.svg" },
            { symbol: "qrc:/icons/align-justify.svg" }
        ]
        Binding {
            target: alignControl
            property: "currentIndex"
            value: bar.handler.alignment
        }
        onActivated: (index) => {
            bar.handler.setAlignment(index);
            bar.done();
        }
    }

    // A group's end: twice the room.
    GroupGap {}

    // The paragraph's list, as TextEdit's pop-up: its symbol, and a menu of the kinds of
    // marker; None takes the paragraphs out of their list.
    PopUpButton {
        id: listPopUp

        anchors.verticalCenter: parent.verticalCenter
        width: Look.listPopUpWidth
        controlSize: Design.Small
        focusPolicy: Qt.NoFocus
        dark: bar.dark
        model: [""]
        displayText: ""

        SymbolIcon {
            x: 6
            anchors.verticalCenter: parent.verticalCenter
            size: 13
            source: "qrc:/icons/list-bullets.svg"
            color: bar.dark ? Tokens.darkColors.labelsPrimary : Tokens.lightColors.labelsPrimary
        }

        menu: Menu {
            id: listMenu

            controlSize: Design.Small
            dark: bar.dark
            Instantiator {
                model: Look.listStyles
                delegate: MenuItem {
                    required property var modelData
                    text: modelData.label
                    checkable: true
                    checked: modelData.style === bar.handler.listStyle
                    onTriggered: {
                        bar.handler.setListStyle(modelData.style);
                        bar.done();
                    }
                }
                onObjectAdded: (index, object) => listMenu.insertItem(index, object)
                onObjectRemoved: (index, object) => listMenu.removeItem(object)
            }
        }
    }

    PopUpButton {
        id: spacingPopUp

        anchors.verticalCenter: parent.verticalCenter
        width: Look.spacingPopUpWidth
        controlSize: Design.Small
        focusPolicy: Qt.NoFocus
        dark: bar.dark
        // Room for "1.0" whole, as TextEdit shows it.
        leftPadding: 6
        rightPadding: 16
        model: [displayText]
        displayText: bar.handler.lineSpacing.toFixed(bar.handler.lineSpacing * 10 % 1 === 0 ? 1 : 2)
        menu: Menu {
            id: spacingMenu

            controlSize: Design.Small
            dark: bar.dark
            Instantiator {
                model: Look.lineSpacings
                delegate: MenuItem {
                    required property real modelData
                    text: modelData.toFixed(modelData * 10 % 1 === 0 ? 1 : 2)
                    checkable: true
                    checked: Math.abs(modelData - bar.handler.lineSpacing) < 0.01
                    onTriggered: {
                        bar.handler.setLineSpacing(modelData);
                        bar.done();
                    }
                }
                onObjectAdded: (index, object) => spacingMenu.insertItem(index, object)
                onObjectRemoved: (index, object) => spacingMenu.removeItem(object)
            }
        }
    }

    ColorDialog {
        id: textColorDialog

        title: "Text Color"
        onAccepted: {
            bar.handler.setTextColor(selectedColor);
            bar.done();
        }
    }
    ColorDialog {
        id: backgroundColorDialog

        title: "Background Color"
        onAccepted: {
            bar.handler.setBackgroundColor(selectedColor);
            bar.done();
        }
    }
}
