pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSMusic

// The panel at the window's right, on glass: Up Next and Lyrics.
// Up Next: the song playing, then Playing Next (Clear; each can be played at once or taken
// out), or History. Lyrics: the song's own, from its tags; synced lyrics from an online
// service are not here.
Item {
    id: panel

    // "upNext" or "lyrics".
    property string mode: "upNext"
    property bool showHistory: false

    readonly property var song: player.current
    readonly property color tint: Tokens.dark ? Look.tintDark : Look.tint

    Rectangle {
        anchors.fill: parent
        radius: 18
        color: Qt.rgba(Tokens.colors.windowBackground.r, Tokens.colors.windowBackground.g, Tokens.colors.windowBackground.b, 0.78)
    }
    LiquidWave {
        anchors.fill: parent
        size: LiquidWave.Medium
        radius: 18
    }

    // ---- Up Next ---------------------------------------------------------------------------
    Item {
        anchors.fill: parent
        anchors.margins: 14
        visible: panel.mode === "upNext"

        SegmentedControl {
            id: tabs
            anchors.horizontalCenter: parent.horizontalCenter
            model: ["Playing Next", "History"]
            currentIndex: panel.showHistory ? 1 : 0
            onActivated: (index) => panel.showHistory = index === 1
        }

        ListView {
            id: list
            y: tabs.height + 12
            width: parent.width
            height: parent.height - y
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: panel.showHistory ? player.history : player.upNext
            T.ScrollBar.vertical: ScrollBar {}

            header: Column {
                width: list.width
                visible: !panel.showHistory
                height: visible ? implicitHeight : 0
                // The song playing.
                Item {
                    width: parent.width
                    height: player.hasCurrent ? 56 : 0
                    visible: player.hasCurrent
                    Artwork {
                        id: nowArt
                        anchors.verticalCenter: parent.verticalCenter
                        width: 44
                        height: 44
                        radius: 5
                        source: panel.song.art || ""
                    }
                    Column {
                        x: nowArt.width + 10
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - x
                        Text {
                            width: parent.width
                            text: panel.song.title || ""
                            elide: Text.ElideRight
                            color: Tokens.colors.labelsPrimary
                            font.pixelSize: WindowMetrics.body
                            font.weight: Font.DemiBold
                        }
                        Text {
                            width: parent.width
                            text: panel.song.artist || ""
                            elide: Text.ElideRight
                            color: Tokens.colors.labelsSecondary
                            font.pixelSize: Tokens.calloutRegular.pixelSize
                        }
                    }
                }
                Item {
                    width: parent.width
                    height: 34
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Playing Next"
                        color: Tokens.colors.labelsPrimary
                        font.pixelSize: WindowMetrics.body
                        font.weight: Font.Bold
                    }
                    Text {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        visible: player.upNext.length > 0
                        text: "Clear"
                        color: panel.tint
                        font.pixelSize: WindowMetrics.body
                        ActionArea {
                            label: "Clear Playing Next"
                            onClicked: player.clearUpNext()
                        }
                    }
                }
            }

            delegate: Item {
                id: entry
                required property var modelData
                required property int index
                width: list.width
                height: 48
                HoverHandler { id: hover }
                Rectangle {
                    anchors.fill: parent
                    radius: 8
                    visible: hover.hovered
                    color: Tokens.dark ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(0, 0, 0, 0.04)
                }
                Artwork {
                    id: art
                    x: 4
                    anchors.verticalCenter: parent.verticalCenter
                    width: 36
                    height: 36
                    radius: 4
                    source: entry.modelData.art || ""
                }
                Column {
                    x: art.x + art.width + 10
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - x - 40
                    Text {
                        width: parent.width
                        text: entry.modelData.title
                        elide: Text.ElideRight
                        color: Tokens.colors.labelsPrimary
                        font.pixelSize: WindowMetrics.body
                    }
                    Text {
                        width: parent.width
                        text: entry.modelData.artist
                        elide: Text.ElideRight
                        color: Tokens.colors.labelsSecondary
                        font.pixelSize: Tokens.calloutRegular.pixelSize
                    }
                }
                Text {
                    anchors.right: parent.right
                    anchors.rightMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !hover.hovered || panel.showHistory
                    text: entry.modelData.durationText
                    color: Tokens.colors.labelsSecondary
                    font.pixelSize: Tokens.calloutRegular.pixelSize
                }
                // Taken out of Up Next.
                Glyph {
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    visible: hover.hovered && !panel.showHistory
                    width: 12
                    height: 12
                    name: "close"
                    color: Tokens.colors.labelsSecondary
                    ActionArea {
                        label: qsTr("Remove from queue")
                        anchors.margins: -6
                        onClicked: player.removeFromQueue(entry.modelData.index)
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    anchors.rightMargin: 30
                    onDoubleClicked: {
                        if (panel.showHistory)
                            player.playNext([entry.modelData.path]), player.next();
                        else
                            player.jumpTo(entry.modelData.index);
                    }
                }
            }

            footer: Item {
                width: list.width
                height: 60
                Text {
                    anchors.centerIn: parent
                    visible: list.count === 0
                    text: panel.showHistory ? "No History" : "No Songs Playing Next"
                    color: Tokens.colors.labelsSecondary
                    font.pixelSize: WindowMetrics.body
                }
                Text {
                    anchors.centerIn: parent
                    visible: panel.showHistory && list.count > 0
                    text: "Clear"
                    color: panel.tint
                    font.pixelSize: WindowMetrics.body
                    ActionArea {
                        label: "Clear History"
                        onClicked: player.clearHistory()
                    }
                }
            }
        }
    }

    // ---- Lyrics ----------------------------------------------------------------------------
    Flickable {
        anchors.fill: parent
        anchors.margins: 18
        visible: panel.mode === "lyrics"
        clip: true
        contentHeight: lyricsText.implicitHeight + 40
        boundsBehavior: Flickable.StopAtBounds
        T.ScrollBar.vertical: ScrollBar {}

        Text {
            id: lyricsText
            width: parent.width
            wrapMode: Text.WordWrap
            text: !player.hasCurrent ? "" : (panel.song.lyrics || "")
            color: Tokens.colors.labelsPrimary
            font.pixelSize: 20
            font.weight: Font.Bold
            lineHeight: 1.25
        }
        Column {
            anchors.centerIn: parent
            visible: lyricsText.text === ""
            spacing: 6
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: player.hasCurrent ? "No Lyrics" : "Nothing Playing"
                color: Tokens.colors.labelsSecondary
                font.pixelSize: Tokens.title2Regular.pixelSize
                font.weight: Font.Bold
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(implicitWidth, panel.width - 40)
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                visible: player.hasCurrent
                text: "This song has no lyrics in its tags."
                color: Tokens.colors.labelsTertiary
                font.pixelSize: Tokens.calloutRegular.pixelSize
            }
        }
    }
}
