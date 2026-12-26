import QtQuick
import QtQuick.Effects
import WaveOS.Design
import WaveOSStore

// The large card at the top of Discover and Play: the app's screenshot at the right, and at
// the left a panel of one flat colour (Look.artPanel, measured) with a line in
// capitals, WaveOS's headline, and the app's summary at its foot. An app with no
// screenshot, or one that cannot be had, shows its icon large on the panel's colour
// instead. Pressed, the app's page.
Item {
    id: card

    property var app: ({})
    property string eyebrow
    property string title

    signal chosen(string key)

    implicitHeight: Look.heroHeight
    // Until the picture has come (or where there is none), the icon on the panel's colour:
    // the panel and its words never wait for the picture.
    readonly property bool missing: picture.status !== Image.Ready

    // The faint grey until the picture comes, and the shape the card is cut to.
    SquircleRect {
        anchors.fill: parent
        radius: Look.cardRadius
        color: Tokens.colors.fillsOpaqueQuaternary
    }
    SquircleRect {
        id: shape
        anchors.fill: parent
        radius: Look.cardRadius
        color: "black"
        visible: false
        layer.enabled: true
    }

    Item {
        id: content
        anchors.fill: parent
        visible: false
        layer.enabled: true

        Rectangle {
            anchors.fill: parent
            color: Tokens.dark ? Look.artPanelDark : Look.artPanel
        }
        AppIcon {
            visible: card.missing && (card.app.icon || "") !== ""
            x: Look.heroPanel + (parent.width - Look.heroPanel - width) / 2
            anchors.verticalCenter: parent.verticalCenter
            size: Math.round(parent.height * Look.artIcon)
            source: card.app.icon || ""
        }
        Image {
            id: picture
            x: Look.heroPanel
            width: parent.width - x
            height: parent.height
            source: card.app.screenshot || ""
            sourceSize.width: 1248
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            opacity: status === Image.Ready ? 1 : 0
        }

    }
    MultiEffect {
        anchors.fill: parent
        source: content
        maskEnabled: true
        maskSource: shape
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1
    }

    Text {
        x: Look.heroInset
        y: Look.heroEyebrowBaseline - baselineOffset
        width: Look.heroPanel - 2 * Look.heroInset
        text: card.eyebrow.toUpperCase()
        elide: Text.ElideRight
        color: "white"
        font.pixelSize: Look.heroEyebrowSize
        font.weight: Font.Bold
    }
    Text {
        x: Look.heroInset
        y: Look.heroTitleBaseline - baselineOffset
        width: Look.heroPanel - 2 * Look.heroInset
        text: card.title
        wrapMode: Text.WordWrap
        maximumLineCount: 4
        elide: Text.ElideRight
        lineHeightMode: Text.FixedHeight
        lineHeight: Look.heroTitleLine
        color: "white"
        font.pixelSize: Look.heroTitleSize
        font.weight: Font.Medium
    }
    Text {
        x: Look.heroInset
        width: Look.heroPanel - 2 * Look.heroInset
        // Its last line's baseline the measured distance above the card's foot.
        y: card.height - Look.heroFootBottom - (lineCount - 1) * Look.heroFootLine - baselineOffset
        text: card.app.summary || ""
        wrapMode: Text.WordWrap
        maximumLineCount: 3
        elide: Text.ElideRight
        lineHeightMode: Text.FixedHeight
        lineHeight: Look.heroFootLine
        color: "white"
        font.pixelSize: Look.heroFootSize
        font.weight: Font.Medium
    }

    MouseArea {
        anchors.fill: parent
        onClicked: if (card.app.key) card.chosen(card.app.key)
    }
}
