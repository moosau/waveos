pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSMusic

// The player, floating over the foot of the window: a capsule of glass
// 54 points tall with Shuffle, Previous, Play, Next and Repeat at its left; in its middle
// the song (its artwork, its name, its artist and album, and how far it has played, which
// can be dragged), or the note while nothing plays; and at its right Lyrics, Up Next, the
// output the sound goes to and the volume.
Item {
    id: bar

    signal lyricsToggled()
    signal upNextToggled()
    signal songClicked()
    property bool lyricsOpen: false
    property bool upNextOpen: false

    height: Look.playerHeight

    readonly property color ink: Tokens.colors.labelsPrimary
    readonly property color toolInk: Tokens.dark ? Look.playerToolDark : Look.playerTool
    readonly property color dim: Tokens.colors.labelsSecondary
    readonly property color tint: Tokens.dark ? Look.tintDark : Look.tint
    readonly property var song: player.current

    LiquidWave {
        anchors.fill: parent
        size: LiquidWave.Medium
        radius: height / 2
    }

    component Control: Item {
        required property string actionName
        id: control
        property string symbol
        property real size: 16
        property color color: bar.ink
        property bool enabled: true
        property bool on: false
        signal clicked()
        width: 28
        height: 28
        Rectangle {
            anchors.centerIn: parent
            width: 28
            height: 28
            radius: 14
            visible: control.on
            color: Tokens.dark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.07)
        }
        SymbolIcon {
            anchors.centerIn: parent
            size: control.size
            source: Look.sym(control.symbol)
            color: control.color
            opacity: !control.enabled ? Look.playerIdle : press.pressed ? 0.55 : 1
        }
        ActionArea {
            label: control.actionName
            id: press
            anchors.margins: -4
            enabled: control.enabled
            onClicked: control.clicked()
        }
    }

    // ---- the left: Shuffle, Previous, Play, Next, Repeat --------------------------------
    Control {
        actionName: qsTr("Shuffle")
        x: Look.playerLeft[0] - width / 2
        anchors.verticalCenter: parent.verticalCenter
        symbol: "music-shuffle"
        size: Look.shuffleSize
        opacity: player.hasCurrent || player.shuffle ? 1 : Look.playerIdle
        color: player.shuffle ? bar.tint : bar.dim
        on: player.shuffle
        onClicked: player.shuffle = !player.shuffle
    }
    Control {
        actionName: qsTr("Previous track")
        x: Look.playerLeft[1] - width / 2
        anchors.verticalCenter: parent.verticalCenter
        symbol: "music-previous"
        size: Look.skipSize
        enabled: player.hasCurrent
        onClicked: player.previous()
    }
    Control {
        actionName: player.playing ? qsTr("Pause") : qsTr("Play")
        x: Look.playerLeft[2] - width / 2
        anchors.verticalCenter: parent.verticalCenter
        symbol: player.playing ? "music-pause" : "music-play"
        size: Look.playSize
        enabled: player.hasCurrent || library.count > 0
        onClicked: player.hasCurrent ? player.playPause() : bar.songClicked()
    }
    Control {
        actionName: qsTr("Next track")
        x: Look.playerLeft[3] - width / 2
        anchors.verticalCenter: parent.verticalCenter
        symbol: "music-next"
        size: Look.skipSize
        enabled: player.canGoNext
        onClicked: player.next()
    }
    Control {
        actionName: qsTr("Repeat")
        x: Look.playerLeft[4] - width / 2
        anchors.verticalCenter: parent.verticalCenter
        symbol: player.repeat === 2 ? "music-repeat-one" : "music-repeat"
        size: Look.repeatSize
        opacity: player.hasCurrent || player.repeat > 0 ? 1 : Look.playerIdle
        color: player.repeat > 0 ? bar.tint : bar.dim
        on: player.repeat > 0
        onClicked: player.repeat = (player.repeat + 1) % 3
    }

    // ---- the middle: the song -------------------------------------------------------------
    Item {
        id: middle
        x: Look.playerLeft[4] + 26
        width: parent.width - x - Look.playerRight[0] - 26
        height: parent.height

        // Nothing playing: the note, as Music shows its logo.
        SymbolIcon {
            anchors.centerIn: parent
            visible: !player.hasCurrent
            size: Look.noteSize
            source: Look.sym("music-note")
            color: bar.dim
        }

        Item {
            anchors.fill: parent
            visible: player.hasCurrent

            Artwork {
                id: art
                x: 4
                anchors.verticalCenter: parent.verticalCenter
                width: 38
                height: 38
                radius: 5
                source: bar.song.art || ""
                ActionArea {
                    label: bar.song.title || "Show Song"
                    onClicked: bar.songClicked()
                }
            }
            Column {
                x: art.x + art.width + 10
                width: parent.width - x - 8
                y: 8
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: bar.song.title || ""
                    elide: Text.ElideRight
                    color: bar.ink
                    font.pixelSize: Tokens.calloutRegular.pixelSize
                    font.weight: Font.DemiBold
                }
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: [bar.song.artist || "", bar.song.album || ""].filter(s => s !== "").join(" — ")
                    elide: Text.ElideRight
                    color: bar.dim
                    font.pixelSize: WindowMetrics.caption
                }
            }
            // How far it has played: a hairline at the foot, which can be dragged; the
            // times show at its ends while the pointer is over it.
            Item {
                id: scrub
                x: art.x + art.width + 10
                width: parent.width - x - 8
                y: parent.height - 12
                height: 10
                readonly property real fraction: player.duration > 0 ? Math.min(1, (dragArea.pressed ? dragArea.value : player.position) / player.duration) : 0
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: dragArea.containsMouse || dragArea.pressed ? 4 : 3
                    radius: height / 2
                    color: Tokens.dark ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(0, 0, 0, 0.12)
                    Rectangle {
                        width: parent.width * scrub.fraction
                        height: parent.height
                        radius: parent.radius
                        color: Tokens.dark ? Qt.rgba(1, 1, 1, 0.65) : Qt.rgba(0, 0, 0, 0.45)
                    }
                }
                MouseArea {
                    id: dragArea
                    anchors.fill: parent
                    anchors.topMargin: -4
                    anchors.bottomMargin: -2
                    hoverEnabled: true
                    property real value: 0
                    function at(x) {
                        return Math.max(0, Math.min(1, x / width)) * player.duration;
                    }
                    onPressed: (event) => value = at(event.x)
                    onPositionChanged: (event) => { if (pressed) value = at(event.x); }
                    onReleased: player.seek(value)
                }
            }
            Text {
                visible: dragArea.containsMouse || dragArea.pressed
                anchors.left: scrub.left
                anchors.bottom: scrub.top
                text: bar.time(dragArea.pressed ? dragArea.value : player.position)
                color: bar.dim
                font.pixelSize: 9
                font.features: { "tnum": 1 }
            }
            Text {
                visible: dragArea.containsMouse || dragArea.pressed
                anchors.right: scrub.right
                anchors.bottom: scrub.top
                text: "-" + bar.time(Math.max(0, player.duration - (dragArea.pressed ? dragArea.value : player.position)))
                color: bar.dim
                font.pixelSize: 9
                font.features: { "tnum": 1 }
            }
        }
    }

    function time(ms) {
        const s = Math.floor(ms / 1000);
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
    }

    // ---- the right: Lyrics, Up Next, the output, the volume ------------------------------
    Control {
        actionName: qsTr("Lyrics")
        x: parent.width - Look.playerRight[0] - width / 2
        anchors.verticalCenter: parent.verticalCenter
        symbol: "music-lyrics"
        size: Look.lyricsSize
        on: bar.lyricsOpen
        color: bar.lyricsOpen ? bar.tint : bar.toolInk
        onClicked: bar.lyricsToggled()
    }
    Control {
        actionName: qsTr("Queue")
        x: parent.width - Look.playerRight[1] - width / 2
        anchors.verticalCenter: parent.verticalCenter
        symbol: "music-queue"
        size: Look.queueSize
        on: bar.upNextOpen
        color: bar.upNextOpen ? bar.tint : bar.toolInk
        onClicked: bar.upNextToggled()
    }
    Control {
        actionName: qsTr("Audio output")
        id: outputButton
        x: parent.width - Look.playerRight[2] - width / 2
        anchors.verticalCenter: parent.verticalCenter
        symbol: "audio-output"
        size: Look.outputSize
        color: bar.toolInk
        onClicked: outputMenu.popup(outputButton, outputButton.width / 2 - 140, -outputMenu.implicitHeight - 10)
    }
    Control {
        actionName: qsTr("Volume")
        id: volumeButton
        x: parent.width - Look.playerRight[3] - width / 2
        anchors.verticalCenter: parent.verticalCenter
        symbol: player.muted || player.volume === 0 ? "volume-muted" : player.volume < 0.5 ? "volume-low" : "volume-high"
        size: Look.volumeSize
        onClicked: volumePopup.open()
    }

    // The outputs: the speakers the computer can play to.
    Menu {
        id: outputMenu
        popupType: T.Popup.Window
        MenuHeader { text: "Play To" }
        Instantiator {
            model: player.outputs
            delegate: MenuItem {
                required property var modelData
                text: modelData.name
                checkable: true
                checked: modelData.current
                onTriggered: player.setOutput(modelData.id)
            }
            onObjectAdded: (index, object) => outputMenu.insertItem(index + 1, object)
            onObjectRemoved: (index, object) => outputMenu.removeItem(object)
        }
    }

    // The volume: a slider on glass above the button.
    T.Popup {
        id: volumePopup
        popupType: T.Popup.Window
        parent: volumeButton
        x: volumeButton.width / 2 - width / 2
        y: -height - 12
        width: 200
        height: 44
        padding: 0
        background: LiquidWave {
            size: LiquidWave.Medium
            radius: height / 2
        }
        contentItem: Item {
            SymbolIcon {
                x: 12
                anchors.verticalCenter: parent.verticalCenter
                size: 14
                source: Look.sym("volume-low")
                color: bar.dim
                ActionArea {
                    label: player.muted ? "Unmute" : "Mute"
                    onClicked: player.muted = !player.muted
                }
            }
            Slider {
                x: 34
                width: parent.width - 68
                anchors.verticalCenter: parent.verticalCenter
                controlSize: Design.Small
                from: 0
                to: 1
                value: player.muted ? 0 : player.volume
                onMoved: {
                    player.muted = false;
                    player.volume = value;
                }
            }
            SymbolIcon {
                anchors.right: parent.right
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                size: 14
                source: Look.sym("volume-high")
                color: bar.dim
            }
        }
    }
}
