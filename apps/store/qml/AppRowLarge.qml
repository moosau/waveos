import QtQuick
import WaveOS.Design
import WaveOSStore

// An app in Develop's lists, as WaveOS's Store has them there: its icon large, its
// name and summary beside it, Get under them, and a hairline under, from the name to the
// right edge (Look.large*). Pressed anywhere but the button, the app's page.
Item {
    id: row

    required property var app
    property bool rule: true

    signal chosen(string key)

    height: Look.largePitch

    ActionArea {
        label: row.app.name || "Open App"
        onClicked: row.chosen(row.app.key)
    }

    AppIcon {
        x: Look.largeIconX
        size: Look.largeIcon
        source: row.app.icon || ""
    }

    Text {
        id: name
        x: Look.largeTextX
        y: Look.largeNameBaseline - baselineOffset
        width: parent.width - x
        text: row.app.name || ""
        elide: Text.ElideRight
        color: Tokens.colors.labelsPrimary
        font.pixelSize: Look.largeNameSize
        font.weight: Font.Medium
    }
    Text {
        x: Look.largeTextX
        y: Look.largeSummaryBaseline - baselineOffset
        width: name.width
        text: row.app.summary || ""
        elide: Text.ElideRight
        color: Tokens.colors.labelsSecondary
        font.pixelSize: Look.summarySize
        font.letterSpacing: Tokens.textSpacing(Look.summarySize)
    }

    GetButton {
        appKey: row.app.key
        x: Look.largeTextX
        y: Look.largeButtonCentre - height / 2
    }

    Hairline {
        visible: row.rule
        x: Look.largeTextX
        y: Look.largeRule
        width: parent.width - x
    }
}