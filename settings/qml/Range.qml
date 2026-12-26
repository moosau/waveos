import QtQuick
import WaveOS.Design
import WaveOSSettings

// A slider between two named ends, as Settings draws Tracking speed: the design
// system's Slider, with its tick marks, and under its ends "Slow" at the left and "Fast" at
// the right in the kit's small label type. The kit's Slider has no names for its ends.
Column {
    id: range

    property real from: 0
    property real to: 1
    property real value: 0
    property string low: ""
    property string high: ""
    // Whole numbers only.
    property bool whole: false
    // How many tick marks, one at each end and the rest evenly between; none under 2. A
    // slider of whole numbers has one at each number unless told otherwise.
    property int ticks: whole && to - from >= 1 && to - from <= 20 ? Math.round(to - from) + 1 : 0
    signal moved(real value)

    width: Look.sliderWidth

    Slider {
        width: parent.width
        from: range.from
        to: range.to
        value: range.value
        stepSize: range.whole ? 1 : 0
        tickMarks: range.ticks >= 2 ? range.ticks : 0
        onMoved: range.moved(range.whole ? Math.round(value) : value)
    }
    Item {
        visible: range.low !== "" || range.high !== ""
        width: parent.width
        height: Tokens.caption1RegularLineHeight

        Text {
            text: range.low
            color: Tokens.colors.labelsPrimary
            font: Tokens.caption1Regular
        }
        Text {
            anchors.right: parent.right
            text: range.high
            color: Tokens.colors.labelsPrimary
            font: Tokens.caption1Regular
        }
    }
}
