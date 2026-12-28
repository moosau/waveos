pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design
import WaveOSPreview

// Adjust Size, as Preview's sheet: the width and height, in pixels or percent, scaled in
// proportion unless that is turned off, and the size it comes to.
Sheet {
    id: sheet

    // The picture's size now.
    property size original: Qt.size(1, 1)
    // Asked to resize to `width` by `height` pixels.
    signal resized(int width, int height)

    property bool percent: false
    property bool proportional: true
    property real newWidth: original.width
    property real newHeight: original.height

    onAboutToShow: {
        percent = false;
        proportional = true;
        newWidth = original.width;
        newHeight = original.height;
        widthField.text = String(original.width);
        heightField.text = String(original.height);
        widthField.forceActiveFocus();
        widthField.selectAll();
    }

    function shown(pixels, along) {
        return percent ? String(Math.round(pixels / along * 1000) / 10) : String(Math.round(pixels));
    }
    function pixels(text, along) {
        const n = Number(text);
        if (!(n > 0))
            return 0;
        return percent ? n / 100 * along : n;
    }
    function widthTyped(text) {
        const w = pixels(text, original.width);
        if (w <= 0)
            return;
        newWidth = w;
        if (proportional) {
            newHeight = w * original.height / original.width;
            heightField.text = shown(newHeight, original.height);
        }
    }
    function heightTyped(text) {
        const h = pixels(text, original.height);
        if (h <= 0)
            return;
        newHeight = h;
        if (proportional) {
            newWidth = h * original.width / original.height;
            widthField.text = shown(newWidth, original.width);
        }
    }

    Column {
        spacing: 12
        width: 320

        Text {
            text: "Adjust Size"
            font.pixelSize: WindowMetrics.body
            font.weight: Font.DemiBold
            color: Tokens.colors.labelsPrimary
        }

        Grid {
            columns: 3
            columnSpacing: 8
            rowSpacing: 8
            verticalItemAlignment: Grid.AlignVCenter

            Text { width: 60; horizontalAlignment: Text.AlignRight; text: "Width:"; font.pixelSize: WindowMetrics.body; color: Tokens.colors.labelsPrimary }
            TextField {
                id: widthField
                width: 100
                onTextEdited: sheet.widthTyped(text)
                Keys.onReturnPressed: ok.clicked()
            }
            PopUpButton {
                width: 110
                model: ["pixels", "percent"]
                currentIndex: sheet.percent ? 1 : 0
                onActivated: (index) => {
                    sheet.percent = index === 1;
                    widthField.text = sheet.shown(sheet.newWidth, sheet.original.width);
                    heightField.text = sheet.shown(sheet.newHeight, sheet.original.height);
                }
            }

            Text { width: 60; horizontalAlignment: Text.AlignRight; text: "Height:"; font.pixelSize: WindowMetrics.body; color: Tokens.colors.labelsPrimary }
            TextField {
                id: heightField
                width: 100
                onTextEdited: sheet.heightTyped(text)
                Keys.onReturnPressed: ok.clicked()
            }
            Item { width: 1; height: 1 }
        }

        CheckBox {
            text: "Scale proportionally"
            checked: sheet.proportional
            onToggled: {
                sheet.proportional = checked;
                if (checked)
                    sheet.widthTyped(widthField.text);
            }
        }

        Text {
            text: "Resulting size: " + Math.round(sheet.newWidth) + " × " + Math.round(sheet.newHeight) + " pixels"
            font.pixelSize: Tokens.calloutRegular.pixelSize
            color: Tokens.colors.labelsSecondary
        }

        Item {
            width: parent.width
            height: ok.height
            Row {
                anchors.right: parent.right
                spacing: 12
                PushButton {
                    text: "Cancel"
                    onClicked: sheet.close()
                }
                PushButton {
                    id: ok
                    text: "OK"
                    style: PushButton.Preferred
                    enabled: sheet.newWidth >= 1 && sheet.newHeight >= 1
                    onClicked: {
                        sheet.resized(Math.round(sheet.newWidth), Math.round(sheet.newHeight));
                        sheet.close();
                    }
                }
            }
        }
    }
}
