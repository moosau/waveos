import QtQuick
import WaveOS.Design as D
import WaveOSShell

Item {
    id: spotGlass
    property real radius: Look.searchRadius

    Glass {
        anchors.fill: parent
        radius: spotGlass.radius
        rimBright: Look.searchRim
        rimDim: "transparent"
        rimOneSided: true
        hairline: "transparent"
    }
    D.SquircleRect {
        anchors.fill: parent
        radius: spotGlass.radius
        color: Look.searchWash
    }
}
