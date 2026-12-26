import QtQuick
import QtQuick.Effects

// One of the line icons in icons/, drawn in the status colour over the wallpaper.
Item {
    id: statusIcon

    // File name in icons/, without the extension.
    property string name: ""

    property real size: Config.statusAreaIconSize * Config.generalScale
    // Left out for an icon drawn inside something that already casts one.
    property bool shadow: true

    width: size
    height: size

    // The icon gives only its shape: the colour is cut out of a plain fill by it. Tinting
    // the picture itself left the parts of an icon that are drawn dark, dark.
    Image {
        id: glyph
        anchors.fill: parent
        source: Config.getIcon(statusIcon.name)
        sourceSize: Qt.size(width, height)
        visible: false
        layer.enabled: true
    }
    Rectangle {
        id: ink
        anchors.fill: parent
        color: Config.statusAreaColor
        visible: false
        layer.enabled: true
    }
    Item {
        id: inked
        anchors.fill: parent
        visible: false
        layer.enabled: true

        MultiEffect {
            anchors.fill: parent
            source: ink
            maskEnabled: true
            maskSource: glyph
        }
    }

    MultiEffect {
        anchors.fill: parent
        source: inked
        shadowEnabled: statusIcon.shadow
        shadowColor: Config.textShadowColor
        shadowBlur: Config.textShadowBlur
        shadowVerticalOffset: Config.textShadowOffset * Config.generalScale
    }
}
