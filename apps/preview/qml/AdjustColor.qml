pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design
import WaveOSPreview

// Adjust Color, as Preview's panel: a slider for each of exposure, contrast, highlights,
// shadows, saturation, temperature, tint, sepia and sharpness, the picture changing as they
// move; Reset All, and Done, which keeps the change (one step to undo). It floats at the
// window's right, under the markup toolbar.
Item {
    id: panel

    required property MarkupController host
    // The picture's editor.
    required property PictureEditor editor

    readonly property var rows: [
        { key: "exposure", name: "Exposure", from: -2, to: 2, rest: 0 },
        { key: "contrast", name: "Contrast", from: -1, to: 1, rest: 0 },
        { key: "highlights", name: "Highlights", from: -1, to: 1, rest: 0 },
        { key: "shadows", name: "Shadows", from: -1, to: 1, rest: 0 },
        { key: "saturation", name: "Saturation", from: 0, to: 2, rest: 1 },
        { key: "temperature", name: "Temperature", from: -1, to: 1, rest: 0 },
        { key: "tint", name: "Tint", from: -1, to: 1, rest: 0 },
        { key: "sepia", name: "Sepia", from: 0, to: 1, rest: 0 },
        { key: "sharpness", name: "Sharpness", from: 0, to: 1, rest: 0 }
    ]
    property var values: ({})

    function value(key) {
        const row = rows.find(r => r.key === key);
        return values[key] !== undefined ? values[key] : row.rest;
    }
    function set(key, v) {
        const next = Object.assign({}, values);
        next[key] = v;
        values = next;
        redraw.restart();
    }
    function resetAll() {
        values = ({});
        editor.preview({});
    }
    function open() {
        values = ({});
        visible = true;
    }
    function finish() {
        if (Object.keys(values).length > 0) {
            host.record();
            editor.applyAdjustments(values);
        } else {
            editor.applyAdjustments({});
        }
        values = ({});
        visible = false;
    }

    visible: false
    width: 300
    height: body.implicitHeight + 24

    // The picture is drawn again a moment after the sliders stop, not at every step.
    Timer {
        id: redraw
        interval: 40
        onTriggered: panel.editor.preview(panel.values)
    }

    KitShadow {
        anchors.fill: parent
        shadows: Tokens.windowShadow
        radius: 12
    }
    Rectangle {
        anchors.fill: parent
        radius: 12
        color: Tokens.colors.windowBackground
        border.width: Tokens.dark ? 1 : 0
        border.color: Tokens.colors.windowRim
    }
    // Clicks stay in the panel.
    MouseArea {
        anchors.fill: parent
    }

    Column {
        id: body
        x: 16
        y: 12
        width: parent.width - 32
        spacing: 6

        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: "Adjust Color"
            font.pixelSize: WindowMetrics.body
            font.weight: Font.DemiBold
            color: Tokens.colors.labelsPrimary
        }

        Repeater {
            model: panel.rows
            delegate: Item {
                id: line
                required property var modelData
                width: body.width
                height: 26
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 86
                    text: line.modelData.name + ":"
                    horizontalAlignment: Text.AlignRight
                    font.pixelSize: Tokens.calloutRegular.pixelSize
                    color: Tokens.colors.labelsPrimary
                }
                Slider {
                    x: 94
                    width: parent.width - 94
                    anchors.verticalCenter: parent.verticalCenter
                    controlSize: Design.Small
                    centerBiased: line.modelData.from < 0
                    from: line.modelData.from
                    to: line.modelData.to
                    value: panel.value(line.modelData.key)
                    onMoved: panel.set(line.modelData.key, value)
                }
            }
        }

        Item {
            width: parent.width
            height: done.height + 6
            PushButton {
                y: 6
                text: "Reset All"
                onClicked: panel.resetAll()
            }
            PushButton {
                id: done
                y: 6
                anchors.right: parent.right
                text: "Done"
                style: PushButton.Preferred
                onClicked: panel.finish()
            }
        }
    }
}
