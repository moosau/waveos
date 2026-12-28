pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design
import WaveOSPreview
import "markup.js" as Markup

// Preview's markup toolbar, the row under the toolbar that the Markup button shows: no
// glass of its own, its symbols grey (the tool in use in the accent colour), in
// three groups with a hairline between. For a PDF: Text Selection, Rectangular Selection
// and Sketch; Shapes, Text, Sign and Note; Shape Style, Border Color, Fill Color and Text
// Style. For a picture: Rectangular Selection, Instant Alpha and Sketch; Shapes, Text, Sign,
// Adjust Color and Adjust Size; and the same four styles. A shape, text box, signature or
// note is put in the middle of what is shown, chosen, to be dragged where it goes; a style
// changes the one chosen, and the next. (Preview's Redact is left out: blacking out text
// means taking it out of the page's own content, which WaveOS cannot rewrite.)
Item {
    id: row

    required property MarkupController host
    readonly property bool pdf: host.isPdf
    readonly property color symbolColor: Tokens.colors.labelsSecondary

    height: Look.markupRowHeight

    function openSignatures() {
        signPopover.open();
    }

    WindowMover {
        anchors.fill: parent
    }

    // A button of the row: its symbol, and a chevron where it opens a menu.
    component RowButton: Item {
        required property string actionName
        id: button

        property url symbol
        property bool chevron: false
        property real chevronRoom: Look.markupChevronRoom
        // The tool in use.
        property bool chosen: false
        // Its menu is open.
        property bool lit: false
        default property alias extra: face.data
        signal clicked

        width: Look.markupButtonWidth + (chevron ? chevronRoom : 0)
        height: Look.markupButtonHeight
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        opacity: enabled ? 1 : 0.4

        Rectangle {
            anchors.fill: parent
            radius: 6
            color: Qt.rgba(Tokens.colors.controlFill.r, Tokens.colors.controlFill.g, Tokens.colors.controlFill.b, 0.1)
            visible: tap.pressed || button.lit
        }
        Item {
            id: face
            width: Look.markupButtonWidth
            height: parent.height
            SymbolIcon {
                anchors.centerIn: parent
                size: Look.markupSymbolSize
                source: button.symbol
                color: button.chosen ? Tokens.colors.accent : row.symbolColor
            }
        }
        SymbolIcon {
            visible: button.chevron
            x: Look.markupButtonWidth + button.chevronRoom - width - 3
            anchors.verticalCenter: parent.verticalCenter
            size: 8
            source: Look.sym("chevron-down")
            color: row.symbolColor
        }
        ActionArea {
            label: button.actionName
            id: tap
            onClicked: button.clicked()
        }
    }

    component Divider: Item {
        width: Look.markupDividerRoom
        height: Look.markupButtonHeight
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        Rectangle {
            anchors.centerIn: parent
            width: 1
            height: 18
            color: Tokens.colors.labelsQuaternary
        }
    }

    // A colour to choose, in a popover.
    component Swatch: Rectangle {
        id: swatch
        property string value
        property bool current: false
        signal picked(string value)
        width: 22
        height: 22
        radius: 11
        color: value === "" ? "transparent" : value
        border.width: current ? 2 : 1
        border.color: current ? Tokens.colors.accent : Qt.rgba(0, 0, 0, 0.2)
        // None: a red stroke across, as Preview marks it.
        Rectangle {
            visible: swatch.value === ""
            anchors.centerIn: parent
            width: parent.width * 0.85
            height: 2
            rotation: -45
            color: "#ff3b30"
        }
        ActionArea {
            label: "Choose " + swatch.value
            onClicked: swatch.picked(swatch.value)
        }
    }

    Row {
        id: items
        x: Look.markupFirstItem
        height: parent.height

        // ---- choosing and drawing ---------------------------------------------------------
        RowButton {
            actionName: qsTr("Text selection")
            visible: row.pdf
            symbol: Look.sym("markup-textselect")
            chosen: row.host.tool === "select"
            onClicked: row.host.setTool("select")
        }
        Item { width: Look.markupSpacing; height: 1; visible: row.pdf }
        RowButton {
            actionName: qsTr("Rectangular selection")
            symbol: Look.sym("markup-rectselect")
            chosen: row.host.tool === "area"
            onClicked: row.host.setTool("area")
        }
        Item { width: Look.markupSpacing; height: 1 }
        RowButton {
            actionName: qsTr("Instant alpha")
            visible: !row.pdf
            symbol: Look.sym("markup-instantalpha")
            chosen: row.host.tool === "alpha"
            onClicked: row.host.setTool(row.host.tool === "alpha" ? "area" : "alpha")
        }
        Item { width: Look.markupSpacing; height: 1; visible: !row.pdf }
        RowButton {
            actionName: qsTr("Sketch")
            symbol: Look.sym("markup-sketch")
            chosen: row.host.tool === "sketch"
            onClicked: row.host.setTool(row.host.tool === "sketch" ? (row.pdf ? "select" : "area") : "sketch")
        }
        Divider {}

        // ---- adding ----------------------------------------------------------------------
        RowButton {
            actionName: qsTr("Shapes")
            id: shapesButton
            symbol: Look.sym("markup-shapes")
            chevron: true
            lit: shapesPopover.visible
            onClicked: shapesPopover.open()
        }
        Item { width: Look.markupSpacing; height: 1 }
        RowButton {
            actionName: qsTr("Text box")
            symbol: Look.sym("markup-textbox")
            onClicked: row.host.addTextBox()
        }
        Item { width: Look.markupSpacing; height: 1 }
        RowButton {
            actionName: qsTr("Sign")
            id: signButton
            symbol: Look.sym("markup-sign")
            chevron: true
            lit: signPopover.visible
            onClicked: signPopover.open()
        }
        Item { width: Look.markupSpacing; height: 1 }
        RowButton {
            actionName: qsTr("Note")
            visible: row.pdf
            symbol: Look.sym("markup-note")
            onClicked: row.host.addNote()
        }
        RowButton {
            actionName: qsTr("Adjust color")
            visible: !row.pdf
            symbol: Look.sym("markup-adjustcolor")
            chosen: row.host.adjustingColor
            onClicked: row.host.showAdjustColor()
        }
        Item { width: Look.markupSpacing; height: 1; visible: !row.pdf }
        RowButton {
            actionName: qsTr("Adjust size")
            visible: !row.pdf
            symbol: Look.sym("markup-adjustsize")
            onClicked: row.host.showAdjustSize()
        }
        Divider {}

        // ---- styles ----------------------------------------------------------------------
        RowButton {
            actionName: qsTr("Shape style")
            id: styleButton
            symbol: Look.sym("markup-shapestyle")
            chevron: true
            lit: stylePopover.visible
            onClicked: stylePopover.open()
        }
        Item { width: Look.markupSpacing; height: 1 }
        RowButton {
            actionName: qsTr("Border color")
            id: borderButton
            chevron: true
            chevronRoom: Look.markupSwatchChevronRoom
            lit: borderPopover.visible
            onClicked: borderPopover.open()
            // Border Color: a square drawn in it.
            Rectangle {
                anchors.centerIn: parent
                width: 14
                height: 14
                radius: 3.5
                color: "transparent"
                border.width: 3
                border.color: row.host.strokeColour === "" ? row.symbolColor : row.host.strokeColour
                Rectangle {
                    anchors.fill: parent
                    radius: 3.5
                    color: "transparent"
                    border.width: 1
                    border.color: Qt.rgba(0, 0, 0, 0.15)
                }
            }
        }
        Item { width: Look.markupSpacing; height: 1 }
        RowButton {
            actionName: qsTr("Fill color")
            id: fillButton
            chevron: true
            chevronRoom: Look.markupSwatchChevronRoom
            lit: fillPopover.visible
            onClicked: fillPopover.open()
            // Fill Color: a square filled with it, or crossed out for none.
            Rectangle {
                anchors.centerIn: parent
                width: 14
                height: 14
                radius: 3.5
                color: row.host.fillColour === "" ? "transparent" : row.host.fillColour
                border.width: 1
                border.color: row.host.fillColour === "" ? row.symbolColor : Qt.rgba(0, 0, 0, 0.15)
                Rectangle {
                    visible: row.host.fillColour === ""
                    anchors.centerIn: parent
                    width: 16
                    height: 1.5
                    rotation: -45
                    color: "#ff3b30"
                }
            }
        }
        Item { width: Look.markupSpacing; height: 1 }
        RowButton {
            actionName: qsTr("Text style")
            id: textStyleButton
            chevron: true
            chevronRoom: Look.markupTextChevronRoom
            lit: textPopover.visible
            onClicked: textPopover.open()
            Text {
                anchors.centerIn: parent
                text: "Aa"
                font.pixelSize: 14
                color: row.symbolColor
            }
        }
    }

    // ---- the popovers ---------------------------------------------------------------------

    // A popover's content on the window's colour: inside the window the window manager
    // cannot blur behind the popover's glass, and the page would show through it.
    component Face: Item {
        default property alias body: inside.data
        implicitWidth: inside.childrenRect.width
        implicitHeight: inside.childrenRect.height
        Rectangle {
            anchors.fill: parent
            radius: Tokens.popoverLooks.radius
            color: Tokens.colors.windowBackground
        }
        Item {
            id: inside
            anchors.fill: parent
        }
    }

    Popover {
        id: shapesPopover
        target: shapesButton
        arrowDirection: Popover.NorthCenter
        Face {
            Grid {
                padding: 10
                columns: 2
                spacing: 4
                Repeater {
                    model: [
                        { kind: "line", tip: "Line" }, { kind: "arrow", tip: "Arrow" },
                        { kind: "rect", tip: "Rectangle" }, { kind: "roundrect", tip: "Rounded Rectangle" },
                        { kind: "oval", tip: "Oval" }, { kind: "star", tip: "Star" },
                        { kind: "hexagon", tip: "Hexagon" }
                    ]
                    delegate: Rectangle {
                        id: cell
                        required property var modelData
                        width: 34
                        height: 30
                        radius: 6
                        color: cellTap.hovered ? Qt.rgba(Tokens.colors.controlFill.r, Tokens.colors.controlFill.g, Tokens.colors.controlFill.b, 0.08) : "transparent"
                        MarkupShape {
                            anchors.centerIn: parent
                            width: 22
                            height: 22
                            zoom: 1
                            pad: 3
                            annotation: {
                                const k = cell.modelData.kind;
                                const base = { x: 0, y: 0, w: 16, h: 16, color: Markup.hexOf(Tokens.colors.labelsPrimary), width: 1.4, fill: "" };
                                if (k === "line" || k === "arrow")
                                    return Object.assign(base, { kind: k, points: [0, 1, 1, 0], width: k === "arrow" ? 1.2 : 1.4 });
                                if (k === "star")
                                    return Object.assign(base, { kind: "polygon", points: Markup.starPoints() });
                                if (k === "hexagon")
                                    return Object.assign(base, { kind: "polygon", points: Markup.hexagonPoints() });
                                return Object.assign(base, { kind: k, y: 2, h: k === "oval" ? 16 : 12 });
                            }
                        }
                        ActionArea {
                            id: cellTap
                            label: cell.modelData.tip
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: {
                                shapesPopover.close();
                                row.host.addShape(cell.modelData.kind);
                            }
                        }
                    }
                }
            }
        }
    }

    Popover {
        id: signPopover
        target: signButton
        arrowDirection: Popover.NorthCenter
        Face {
            Column {
                padding: 10
                spacing: 6
                width: 240

                Text {
                    visible: row.host.signatures.length === 0
                    width: parent.width - 20
                    wrapMode: Text.Wrap
                    text: "No signatures yet."
                    font.pixelSize: Tokens.calloutRegular.pixelSize
                    color: Tokens.colors.labelsSecondary
                }
                Repeater {
                    model: row.host.signatures
                    delegate: Rectangle {
                        id: sig
                        required property var modelData
                        required property int index
                        width: 220
                        height: 56
                        radius: 8
                        color: sigTap.hovered ? Qt.rgba(Tokens.colors.controlFill.r, Tokens.colors.controlFill.g, Tokens.colors.controlFill.b, 0.08) : "transparent"
                        MarkupShape {
                            anchors.centerIn: parent
                            readonly property real tall: 40
                            readonly property real wide: Math.min(180, tall * sig.modelData.aspect)
                            width: wide + 4
                            height: wide / sig.modelData.aspect + 4
                            zoom: 1
                            pad: 2
                            annotation: ({ kind: "ink", x: 0, y: 0, w: wide, h: wide / sig.modelData.aspect,
                                           strokes: sig.modelData.strokes, color: Markup.hexOf(Tokens.colors.labelsPrimary), width: 1.4 })
                        }
                        ActionArea {
                            id: sigTap
                            label: qsTr("Insert signature %1").arg(sig.index + 1)
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: {
                                signPopover.close();
                                row.host.addSignature(sig.index);
                            }
                        }
                        // Taking a signature away: its × while the pointer is over it.
                        Text {
                            visible: sigTap.hovered || removeTap.hovered || sigTap.activeFocus || removeTap.activeFocus
                            anchors.right: parent.right
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            text: "✕"
                            font.pixelSize: Tokens.calloutRegular.pixelSize
                            color: Tokens.colors.labelsSecondary
                            ActionArea {
                                id: removeTap
                                label: qsTr("Remove signature %1").arg(sig.index + 1)
                                anchors.fill: parent
                                anchors.margins: -6
                                hoverEnabled: true
                                onClicked: row.host.removeSignature(sig.index)
                            }
                        }
                    }
                }
                Rectangle {
                    width: 220
                    height: 1
                    color: Tokens.colors.labelsQuaternary
                    visible: row.host.signatures.length > 0
                }
                PushButton {
                    text: "Create Signature…"
                    style: PushButton.Borderless
                    onClicked: {
                        signPopover.close();
                        row.host.createSignature();
                    }
                }
            }
        }
    }

    Popover {
        id: stylePopover
        target: styleButton
        arrowDirection: Popover.NorthCenter
        Face {
            Column {
                padding: 8
                Repeater {
                    model: [0.5, 1, 2, 3, 5, 8]
                    delegate: Rectangle {
                        id: widthRow
                        required property real modelData
                        width: 130
                        height: 24
                        radius: 6
                        color: widthTap.hovered ? Tokens.colors.accent : "transparent"
                        readonly property bool current: Math.abs(row.host.strokeWidth - modelData) < 0.01
                        Text {
                            x: 8
                            anchors.verticalCenter: parent.verticalCenter
                            text: widthRow.current ? "✓" : ""
                            font.pixelSize: Tokens.calloutRegular.pixelSize
                            color: widthTap.hovered ? "white" : Tokens.colors.labelsPrimary
                        }
                        Rectangle {
                            x: 26
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 36
                            height: Math.max(1, widthRow.modelData)
                            radius: height / 2
                            color: widthTap.hovered ? "white" : Tokens.colors.labelsPrimary
                        }
                        ActionArea {
                            id: widthTap
                            label: qsTr("Line width %1").arg(widthRow.modelData)
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: {
                                stylePopover.close();
                                row.host.applyStyle({ width: widthRow.modelData });
                            }
                        }
                    }
                }
            }
        }
    }

    component ColourGrid: Grid {
        id: grid
        property string current
        property bool allowsNone: true
        signal picked(string value)
        padding: 10
        columns: 5
        spacing: 6
        Swatch {
            visible: grid.allowsNone
            value: ""
            current: grid.current === ""
            onPicked: (v) => grid.picked(v)
        }
        Repeater {
            model: Markup.colours
            delegate: Swatch {
                required property var modelData
                value: modelData.value
                current: grid.current.toLowerCase() === modelData.value
                onPicked: (v) => grid.picked(v)
            }
        }
    }

    Popover {
        id: borderPopover
        target: borderButton
        arrowDirection: Popover.NorthCenter
        Face {
            ColourGrid {
                current: row.host.strokeColour
                onPicked: (v) => {
                    borderPopover.close();
                    row.host.applyStyle({ color: v });
                }
            }
        }
    }

    Popover {
        id: fillPopover
        target: fillButton
        arrowDirection: Popover.NorthCenter
        Face {
            ColourGrid {
                current: row.host.fillColour
                onPicked: (v) => {
                    fillPopover.close();
                    row.host.applyStyle({ fill: v });
                }
            }
        }
    }

    Popover {
        id: textPopover
        target: textStyleButton
        arrowDirection: Popover.NorthCenter
        Face {
            Column {
                padding: 10
                spacing: 8
                Row {
                    spacing: 4
                    Repeater {
                        model: [10, 12, 14, 18, 24, 36]
                        delegate: Rectangle {
                            id: sizeCell
                            required property int modelData
                            readonly property bool current: Math.abs(row.host.textSize - modelData) < 0.01
                            width: 34
                            height: 26
                            radius: 6
                            color: current ? Tokens.colors.accent : sizeTap.hovered ? Qt.rgba(Tokens.colors.controlFill.r, Tokens.colors.controlFill.g, Tokens.colors.controlFill.b, 0.08) : "transparent"
                            Text {
                                anchors.centerIn: parent
                                text: sizeCell.modelData
                                font.pixelSize: Tokens.calloutRegular.pixelSize
                                color: sizeCell.current ? "white" : Tokens.colors.labelsPrimary
                            }
                            ActionArea {
                                id: sizeTap
                                label: qsTr("Text size %1").arg(sizeCell.modelData)
                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: row.host.applyStyle({ size: sizeCell.modelData })
                            }
                        }
                    }
                }
                ColourGrid {
                    padding: 0
                    allowsNone: false
                    current: row.host.textColour
                    onPicked: (v) => {
                        textPopover.close();
                        row.host.applyStyle({ textColor: v });
                    }
                }
            }
        }
    }
}
