pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design

// The backing of a control, as its look in Tokens lists it: layers of one colour each at some
// opacity, bottom first, with WaveOS's continuous corners (SquircleRect) (the kit's _Control Backgrounds and _Tracks). The
// whole is as opaque as the look's bezelOpacity, which a control sets as this item's
// opacity: the kit fades a disabled control's backing as one, not layer by layer.
//
// The layers are fixed slots (a look has at most two) rather than a Repeater so that their
// colour and opacity changes animate through the shared Motion tokens: pressing, toggling
// or choosing a control cross-fades instead of snapping.
Item {
    id: bezel

    // [colour name in Palette, opacity] for each layer.
    property var layers: []
    property real radius: 0
    property Palette colors
    // When 0 or more, the opacity every controlFill layer (the grey of a control that is
    // not filled with the accent) is drawn at in place of the look's.
    property real fillOpacity: -1

    Repeater {
        model: 3

        SquircleRect {
            id: layerRect

            required property int index
            readonly property var layerSpec: index < bezel.layers.length ? bezel.layers[index] : null

            anchors.fill: parent
            radius: bezel.radius
            color: layerSpec && bezel.colors ? bezel.colors[layerSpec[0]] : "transparent"
            opacity: layerSpec ? (bezel.fillOpacity >= 0 && layerSpec[0] === "controlFill" ? bezel.fillOpacity : layerSpec[1]) : 0

            Behavior on color {
                ColorAnimation { duration: Motion.instant; easing.type: Motion.outCubic }
            }
            Behavior on opacity {
                NumberAnimation { duration: Motion.instant; easing.type: Motion.outCubic }
            }
        }
    }
}
