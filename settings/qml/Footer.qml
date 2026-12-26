import QtQuick
import WaveOS.Design
import WaveOSSettings

// The buttons under a pane's last box, as WaveOS's Settings puts them: at the
// right, 12 apart, the help button last (Mouse: Advanced…, Set Up Bluetooth Mouse…, ?).
// WaveOS has no help books for the help button to open: it shows `help`, what the pane is
// for and how its settings work, on a popover beside it.
Item {
    id: footer

    // What the help button says; no help button without it.
    property string help: ""
    default property alias buttons: row.data

    width: parent ? parent.width : 0
    height: row.height + Look.footerTop

    Row {
        id: row
        anchors.right: parent.right
        y: Look.footerTop
        spacing: Look.footerSpacing

        HelpButton {
            id: helpButton
            visible: footer.help !== ""
            anchors.verticalCenter: parent.verticalCenter
            onClicked: helpPopover.open()

            Popover {
                id: helpPopover
                target: helpButton
                arrowDirection: Popover.SouthRight

                // Its words, 260 wide and as tall as they wrap to (a wrapping text's own
                // width is its whole line's, which the popover would take).
                Item {
                    implicitWidth: Look.footerHelpWidth
                    implicitHeight: helpText.implicitHeight

                    // Inside the window nothing blurs what is under the popover's glass:
                    // its words are on the window's colour instead, so the rows do not show
                    // through them.
                    Rectangle {
                        anchors.fill: parent
                        radius: Tokens.popoverLooks.radius
                        color: Tokens.colors.windowBackground
                        opacity: 0.94
                    }
                    Text {
                        id: helpText
                        width: parent.width
                        padding: 14
                        wrapMode: Text.Wrap
                        text: footer.help
                        color: Tokens.colors.labelsPrimary
                        font: Tokens.bodyRegular
                    }
                }
            }
        }
    }

    // The help button is always the last, whatever is given before it.
    Component.onCompleted: helpButton.parent = null, helpButton.parent = row
}
