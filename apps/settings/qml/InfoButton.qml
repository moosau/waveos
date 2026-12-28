import QtQuick
import WaveOS.Design
import WaveOSSettings

// The (i) at a row's end, as WaveOS's Battery has it beside Battery Health and Charging:
// an "i" in a thin circle, in the secondary label colour; clicked, it shows `text` on a
// popover beside it, as Footer's help button does.
Item {
    id: info

    property string text: ""

    implicitWidth: Look.infoButtonSize
    implicitHeight: Look.infoButtonSize

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: area.pressed ? Tokens.colors.fillsOpaqueSecondary : "transparent"
        border.width: 1.5
        border.color: Tokens.colors.labelsSecondary
    }
    SymbolIcon {
        anchors.centerIn: parent
        source: "qrc:/symbols/info.svg"
        size: Math.round(parent.width * 0.55)
        color: Tokens.colors.labelsSecondary
    }
    ActionArea {
        label: qsTr("More information")
        id: area
        onClicked: popover.open()
    }

    Popover {
        id: popover
        target: info
        arrowDirection: Popover.NorthRight

        // Its words, as wide as Footer's help and as tall as they wrap to.
        Item {
            implicitWidth: Look.footerHelpWidth
            implicitHeight: words.implicitHeight

            // The window's colour behind the words, so the rows do not show through.
            Rectangle {
                anchors.fill: parent
                radius: Tokens.popoverLooks.radius
                color: Tokens.colors.windowBackground
                opacity: 0.94
            }
            Text {
                id: words
                width: parent.width
                padding: 14
                wrapMode: Text.Wrap
                text: info.text
                color: Tokens.colors.labelsPrimary
                font: Tokens.bodyRegular
            }
        }
    }
}
