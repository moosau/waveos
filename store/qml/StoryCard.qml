import QtQuick
import WaveOS.Design
import WaveOSStore

// One of the two cards under Discover's first: on the Store's pale grey, a line in
// capitals, WaveOS's headline and the app's summary, and the app's screenshot in a circle
// at the right. Pressed, the app's page.
Item {
    id: card

    property var app: ({})
    property string eyebrow
    property string title

    signal chosen(string key)

    implicitHeight: Look.storyHeight

    SquircleRect {
        anchors.fill: parent
        radius: Look.cardRadius
        color: Tokens.dark ? Look.storyFillDark : Look.storyFillLight
    }

    Text {
        x: Look.storyInset
        y: Look.storyEyebrowBaseline - baselineOffset
        width: Look.storyCircleX - x - 12
        text: card.eyebrow.toUpperCase()
        elide: Text.ElideRight
        color: Tokens.colors.labelsSecondary
        font.pixelSize: Look.storyEyebrowSize
        font.weight: Font.DemiBold
    }
    Text {
        id: headline
        x: Look.storyInset
        y: Look.storyTitleBaseline - baselineOffset
        width: Look.storyTextWidth
        text: card.title
        wrapMode: Text.WordWrap
        maximumLineCount: 2
        elide: Text.ElideRight
        lineHeightMode: Text.FixedHeight
        lineHeight: Look.storyTitleLine
        color: Tokens.colors.labelsPrimary
        font.pixelSize: Look.storyTitleSize
        font.weight: Font.Medium
    }
    Text {
        x: Look.storyInset
        // A one-line headline leaves its second line's room to the summary.
        y: Look.storyBodyBaseline - baselineOffset - (headline.lineCount < 2 ? Look.storyTitleLine : 0)
        width: Look.storyTextWidth
        text: card.app.summary || ""
        wrapMode: Text.WordWrap
        maximumLineCount: 4
        elide: Text.ElideRight
        lineHeightMode: Text.FixedHeight
        lineHeight: Look.storyBodyLine
        color: Tokens.colors.labelsSecondary
        font.pixelSize: Look.storyBodySize
    }

    Shot {
        x: Look.storyCircleX
        y: Look.storyCircleY
        width: Look.storyCircle
        height: Look.storyCircle
        radius: width / 2
        edge: false
        source: card.app.screenshot || ""
        icon: card.app.icon || ""
    }

    MouseArea {
        anchors.fill: parent
        onClicked: if (card.app.key) card.chosen(card.app.key)
    }
}
