import QtQuick
import WaveOS.Design as D
import WaveOSShell

Item {
    id: plate
    required property var dock

    readonly property real start: Math.round(dock.plateStart)
    readonly property real along: Math.round(dock.plateEnd - dock.plateStart)
    readonly property real corner: 19 * dock.unit

    x: dock.edge === "left" ? dock.plateOffset : dock.edge === "right" ? parent.width - dock.plateOffset - width : start
    y: dock.vertical ? start : parent.height - dock.plateOffset - height
    width: dock.vertical ? dock.plateThickness : along
    height: dock.vertical ? along : dock.plateThickness

    D.GlassShadow {
        anchors.fill: parent
        anchors.margins: -16
        leftMargin: 16; rightMargin: 16; topMargin: 16; bottomMargin: 16
        radius: plate.corner
        color: Qt.rgba(0, 0, 0, dock.dark ? 0.30 : 0.07)
        offset: 0.5
        blur: 8
    }
    D.GlassBackdrop {
        id: backdrop
        anchors.fill: parent
        radius: plate.corner
        // As good as none, but said: left at 1 it is not set at all, and the window
        // manager strengthens the colours behind the plate by half.
        saturation: 1.001
    }
    D.GlassShaderFace {
        anchors.fill: parent
        anchors.margins: -1
        outset: 1
        radius: plate.corner
        fill: !backdrop.available || D.Design.reducedTransparency ? (dock.dark ? "#e02a2a2e" : "#e0e6e8ec")
            : Look.adjustGlassOpacity(dock.dark ? Qt.rgba(0.16, 0.16, 0.20, 0.34) : Qt.rgba(1, 1, 1, 0.23))
        rimWidth: 0.8
        rimBright: Qt.rgba(1, 1, 1, dock.dark ? 0.34 : 0.33)
        rimDim: Qt.rgba(1, 1, 1, dock.dark ? 0.19 : 0.18)
        innerWidth: 1
        innerBright: Qt.rgba(1, 1, 1, dock.dark ? 0.10 : 0.09)
        innerDim: Qt.rgba(1, 1, 1, dock.dark ? 0.10 : 0.09)
    }
}
