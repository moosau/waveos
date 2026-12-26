import QtQuick
import WaveOS.Design
import WaveOSStore

// One of the two cards at the top of Create, Work and Develop: a line in capitals in the
// accent, WaveOS's headline, the app's summary in grey, and the app's screenshot under
// them. Pressed, the app's page.
Item {
    id: card

    property var app: ({})
    property string eyebrow
    property string title

    signal chosen(string key)

    implicitHeight: Look.featurePictureTop + Look.featurePictureHeight

    Text {
        x: Look.textInset
        y: Look.featureEyebrowBaseline - baselineOffset
        width: parent.width - x
        text: card.eyebrow.toUpperCase()
        elide: Text.ElideRight
        color: Tokens.colors.accent
        font.pixelSize: Look.featureEyebrowSize
        font.weight: Font.DemiBold
    }
    Text {
        x: Look.textInset
        y: Look.featureTitleBaseline - baselineOffset
        width: parent.width - x
        text: card.title
        elide: Text.ElideRight
        color: Tokens.colors.labelsPrimary
        font.pixelSize: Look.featureTitleSize
    }
    Text {
        x: Look.textInset
        y: Look.featureSubBaseline - baselineOffset
        width: parent.width - x
        text: card.app.summary || ""
        elide: Text.ElideRight
        color: Tokens.colors.labelsSecondary
        font.pixelSize: Look.featureTitleSize
    }
    Shot {
        y: Look.featurePictureTop
        width: parent.width
        height: Look.featurePictureHeight
        radius: Look.cardRadius
        source: card.app.screenshot || ""
        icon: card.app.icon || ""
    }

    MouseArea {
        anchors.fill: parent
        onClicked: if (card.app.key) card.chosen(card.app.key)
    }
}
