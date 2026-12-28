import QtQuick
import WaveOS.Design

// One of Adjust's sliders: its name, its value, and the slider under them, from -1 to 1
// with nothing done in the middle (Intensity from 0). A double click on the name puts it back.
Column {
    id: row

    property string label
    property string key
    property real value: 0
    property real from: -1
    property real to: 1

    signal moved(real value)

    spacing: 2

    Item {
        width: row.width
        height: name.implicitHeight
        Text {
            id: name
            text: row.label
            color: Tokens.colors.labelsPrimary
            font.pixelSize: Tokens.calloutRegular.pixelSize
            MouseArea {
                anchors.fill: parent
                onDoubleClicked: row.moved(0)
            }
        }
        Text {
            anchors.right: parent.right
            text: (row.value > 0.005 ? "+" : "") + row.value.toFixed(2)
            color: Math.abs(row.value) > 0.005 ? Tokens.colors.labelsPrimary : Tokens.colors.labelsTertiary
            font.pixelSize: WindowMetrics.caption
            font.features: { "tnum": 1 }
        }
    }
    Slider {
        id: slider
        width: row.width
        controlSize: Design.Small
        centerBiased: row.from < 0
        from: row.from
        to: row.to
        value: row.value
        onMoved: row.moved(value)
    }
}
