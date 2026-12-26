import QtQuick
import WaveOSWeather

// A picture of the weather in its colours (icons/: the sun yellow, clouds white, rain
// blue), as WaveOS's Weather draws its multicoloured symbols.
Image {
    property string name: "sun"
    property real size: 24

    width: size
    height: size
    source: name !== "" ? Look.icon(name) : ""
    sourceSize: Qt.size(size * 2, size * 2)
    fillMode: Image.PreserveAspectFit
    smooth: true
}
