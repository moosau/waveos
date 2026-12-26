import QtQuick
import QtQuick.Effects
import WaveOS.Design
import WaveOSSetup

// One step of Setup: a sign in the accent colour in the middle near the top, and under it
// a column in the middle of the
// panel with the title, in bold, and a few words, both starting at the column's left;
// below them whatever the step is about. The type is the kit's (Title 2, emphasized and
// regular), the colours the design system's.
Item {
    id: step

    required property string title
    property string subtitle: ""
    // The picture: a symbolic icon of the system's icon set by its name, or a symbol by
    // its address (qrc:/symbols/...), drawn in the accent colour. A step with no icon has
    // no picture.
    property string icon: ""
    // A step that is only its title: the title sits in the middle of the step.
    property bool titleOnly: false
    default property alias content: body.data

    readonly property Palette colors: Tokens.colors

    Column {
        id: head
        anchors.horizontalCenter: parent.horizontalCenter
        y: step.titleOnly ? Math.round((parent.height - height) / 2) : 0
        width: Math.min(parent.width, Look.columnWidth)
        topPadding: step.titleOnly ? 0 : Look.signTop

        Item {
            id: badge
            visible: step.icon.length > 0
            anchors.horizontalCenter: parent.horizontalCenter
            width: Look.signSize
            height: Look.signSize

            Image {
                id: sign
                anchors.fill: parent
                sourceSize: Qt.size(width * 2, height * 2)
                source: step.icon.length === 0 ? "" : step.icon.indexOf(":") >= 0 ? step.icon : "image://icon/" + step.icon
                visible: false
                layer.enabled: true
            }
            // The icon set's signs follow the system's text colour; here the sign is cut
            // out of the accent colour, whatever colour it was drawn in. (The design
            // system's symbol in one colour, KitSymbol, is its own, not for programs.)
            Rectangle {
                id: ink
                anchors.fill: parent
                color: step.colors.accentLabel
                visible: false
                layer.enabled: true
            }
            MultiEffect {
                anchors.fill: parent
                source: ink
                maskEnabled: true
                maskSource: sign
            }
        }
        Item {
            width: 1
            height: badge.visible ? Look.signGap : 0
        }
        Text {
            width: parent.width
            wrapMode: Text.WordWrap
            text: step.title
            color: step.colors.labelsPrimary
            font: Tokens.title2Emphasized
            lineHeight: Tokens.title2EmphasizedLineHeight
            lineHeightMode: Text.FixedHeight
        }
        Item {
            width: 1
            height: Look.titleGap
        }
        Text {
            visible: step.subtitle.length > 0
            width: parent.width
            wrapMode: Text.WordWrap
            lineHeight: Look.subtitleLineHeight
            text: step.subtitle
            color: step.colors.labelsSecondary
            font: Tokens.title2Regular
        }
    }

    Item {
        id: body
        anchors {
            top: head.bottom
            topMargin: Look.bodyGap
            bottom: parent.bottom
            left: parent.left
            right: parent.right
        }
    }
}
