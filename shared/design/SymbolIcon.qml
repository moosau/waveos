pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects

// A symbol in one colour, where the kit names one: an icon (any image; its own
// colours are dropped and only its shape kept) filled with one colour, at any size. WaveOS
// draws its own symbols, so the icon is the program's.
//
//     SymbolIcon { source: "qrc:/icons/wifi.svg"; size: 18; color: Tokens.colors.labelsSecondary }
//
// (Named SymbolIcon, not Symbol, so as not to hide JavaScript's Symbol in QML that
// imports the module.)
Item {
    id: symbol

    property url source
    property color color: Tokens.colors.labelsPrimary
    // Its square's side, unless it is given a width and height of its own.
    property real size: 16

    implicitWidth: size
    implicitHeight: size
    visible: source.toString() !== ""

    Image {
        id: shape

        anchors.fill: parent
        visible: false
        // Drawn into a texture of its own, for the mask to read.
        layer.enabled: true
        source: symbol.source
        sourceSize: Qt.size(symbol.width * 2, symbol.height * 2)
        fillMode: Image.PreserveAspectFit
    }

    Rectangle {
        anchors.fill: parent
        color: symbol.color
        layer.enabled: true
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: shape
            // The mask's edge follows the image's own soft edge (its alpha, 0 to 1).
            // MultiEffect's defaults make every pixel the symbol touches at all fully
            // opaque, which drew the symbols thick and jagged.
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1
        }
    }
}
