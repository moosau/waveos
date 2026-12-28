pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design as D
import WaveOSShell

Item {
    id: intro
    required property string heading
    required property string description
    property bool widgets: false
    readonly property D.Palette colors: D.Tokens.colors
    width: parent.width
    height: ControlMetrics.controlEditCardHeight

    D.SquircleRect {
        anchors.fill: parent
        radius: ControlMetrics.controlEditCardRadius
        color: ControlMetrics.controlEditCard
    }
    Text {
        id: cardTitle
        x: ControlMetrics.controlEditCardTextX
        y: ControlMetrics.controlEditCardTitleY
        text: intro.heading
        color: intro.colors.labelsPrimary
        font: ControlMetrics.controlEditCardTitle
    }
    Text {
        x: ControlMetrics.controlEditCardTextX
        y: ControlMetrics.controlEditCardBodyY
        width: parent.width - x - ControlMetrics.controlEditPictureWidth - ControlMetrics.controlEditPictureInset - ControlMetrics.controlEditCardTextEnd
        wrapMode: Text.WordWrap
        lineHeightMode: Text.FixedHeight
        lineHeight: ControlMetrics.controlEditCardLine
        text: intro.description
        color: intro.colors.labelsPrimary
        font: ControlMetrics.controlEditCardBody
    }

    // The picture: Control Center's tiles beside this panel, drawn small.
    Rectangle {
        x: parent.width - width - ControlMetrics.controlEditPictureInset
        y: ControlMetrics.controlEditPictureInset + 2
        width: ControlMetrics.controlEditPictureWidth
        height: ControlMetrics.controlEditPictureHeight
        radius: 4
        clip: true
        gradient: Gradient {
            GradientStop { position: 0; color: ControlMetrics.controlEditPictureTop }
            GradientStop { position: 1; color: ControlMetrics.controlEditPictureBottom }
        }

        // The panel, and its sidebar.
        Rectangle {
            x: 50; y: 16; width: 98; height: 96; radius: 6
            color: Qt.rgba(1, 1, 1, 0.45)
            Repeater {
                model: 9
                Rectangle {
                    required property int index
                    x: 5; y: 8 + index * 9; width: 26; height: 4; radius: 2
                    color: Qt.rgba(1, 1, 1, index === 0 ? 0.9 : 0.6)
                }
            }
            Rectangle { x: 36; y: 0; width: 1; height: parent.height; color: Qt.rgba(1, 1, 1, 0.5) }
            Repeater {
                model: [[42, 10, 24, 24], [70, 10, 11, 11], [84, 10, 11, 11], [70, 23, 25, 11],
                        [42, 44, 11, 11], [56, 44, 25, 11], [84, 44, 11, 11], [42, 66, 25, 11], [70, 66, 25, 24]]
                Rectangle {
                    required property var modelData
                    x: modelData[0]; y: modelData[1]; width: modelData[2]; height: modelData[3]
                    radius: Math.min(width, height) / 2
                    color: Qt.rgba(1, 1, 1, 0.55)
                }
            }
        }
        // Control Center's tiles at the right.
        Repeater {
            model: intro.widgets ? [[8, 8, 17, 17], [27, 8, 17, 17], [8, 27, 36, 17]]
                                 : [[156, 8, 18, 9], [176, 8, 18, 18], [156, 19, 18, 9], [156, 30, 9, 9], [165, 30, 9, 9],
                    [176, 30, 18, 9], [156, 41, 38, 9], [156, 52, 38, 9], [156, 64, 9, 9], [166, 64, 9, 9],
                    [176, 64, 9, 9], [186, 64, 9, 9]]
            Rectangle {
                required property var modelData
                x: modelData[0]; y: modelData[1]; width: modelData[2]; height: modelData[3]
                radius: Math.min(width, height) / 2
                color: Qt.rgba(1, 1, 1, 0.6)
            }
        }
        Rectangle { x: 60; y: 118; width: 80; height: 8; radius: 4; color: Qt.rgba(1, 1, 1, 0.35) }
    }
}
