import QtQuick
import WaveOS.Design
import WaveOSStore

// An app in a list, as the Store's lists have them (Create's, Categories'): its icon,
// its name and summary, Get (or Open, or Update) at the right, and a hairline under, from
// the name to the right edge. Pressed anywhere but the button, the app's page.
Item {
    id: row

    required property var app
    property bool rule: true

    signal chosen(string key)

    height: Look.rowPitch

    ActionArea {
        label: row.app.name || "Open App"
        onClicked: row.chosen(row.app.key)
    }

    Item {
        width: Look.iconBox
        height: Look.iconBox

        AppIcon {
            anchors.centerIn: parent
            size: Look.iconSize
            source: row.app.icon || ""
        }
    }

    Text {
        id: name
        x: Look.nameX
        y: Look.nameBaseline - baselineOffset
        width: button.x - x - 12
        text: row.app.name || ""
        elide: Text.ElideRight
        color: Tokens.colors.labelsPrimary
        font: Look.nameFont
    }
    Text {
        x: Look.nameX
        y: Look.summaryBaseline - baselineOffset
        width: name.width
        text: row.app.summary || ""
        elide: Text.ElideRight
        color: Tokens.colors.labelsSecondary
        font.pixelSize: Look.summarySize
        font.letterSpacing: Tokens.textSpacing(Look.summarySize)
    }

    GetButton {
        id: button
        appKey: row.app.key
        anchors.right: parent.right
        y: Look.buttonCentre - height / 2
    }

    Hairline {
        visible: row.rule
        x: Look.nameX
        y: Look.rowRule
        width: parent.width - x
    }
}
