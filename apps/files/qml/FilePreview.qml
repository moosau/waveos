pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Pdf
import QtMultimedia
import WaveOS.Design
import WaveOSFiles

// A file shown whole, as Quick Look and the gallery view show one: a picture at its own
// size (or as large as fits), a PDF's pages to scroll through, the words of a text file on
// a page, a film or a piece of music that plays; anything else as its large icon with its
// name, kind, size and when it was changed, as WaveOS shows what it cannot look inside.
//
// `item` is a file as FolderModel.itemAt gives it.
Item {
    id: preview

    property var item: null
    // Films and music start as soon as they are shown (Quick Look), or wait (the gallery).
    property bool autoplay: false
    // A PDF as one page (the gallery's), or all of its pages to scroll through.
    property bool onePage: false

    readonly property string mime: item ? (item.mimeType || "") : ""
    readonly property string url: item ? item.url : ""
    readonly property string kind: !item || item.isDir ? "other"
        : mime.startsWith("image/") ? "picture"
        : mime === "application/pdf" ? "pdf"
        : mime.startsWith("video/") ? "film"
        : mime.startsWith("audio/") ? "sound"
        : mime.startsWith("text/") || Look.textTypes.indexOf(mime) >= 0 ? "text"
        : "other"
    // How large the content would like to be, for a window that fits it (Quick Look).
    readonly property size natural: {
        if (kind === "picture") {
            // From the picture's header, so that a window can be its size before it shows.
            const size = FileOps.imageSize(url);
            if (size.width > 0)
                return size;
        }
        if (kind === "pdf" || kind === "text")
            return Qt.size(Look.quickLookPageWidth, Look.quickLookPageHeight);
        if (kind === "film" && video.sourceRect.width > 0)
            return Qt.size(video.sourceRect.width, video.sourceRect.height);
        return Qt.size(Look.quickLookOtherWidth, Look.quickLookOtherHeight);
    }

    // A picture, as large as fits and never larger than itself.
    Image {
        id: picture
        anchors.centerIn: parent
        width: Math.min(parent.width, implicitWidth > 0 ? implicitWidth : parent.width)
        height: Math.min(parent.height, implicitHeight > 0 ? implicitHeight : parent.height)
        visible: preview.kind === "picture"
        source: visible ? preview.url : ""
        fillMode: Image.PreserveAspectFit
        asynchronous: true
        autoTransform: true
        // At most twice the screen across: a photograph is not decoded at forty megapixels.
        sourceSize.width: Math.min(4096, Screen.width * 2)
        sourceSize.height: Math.min(4096, Screen.height * 2)
        mipmap: true
    }

    // A PDF: made only for one, as a document with nothing to open complains of it.
    Loader {
        anchors.fill: parent
        active: preview.kind === "pdf"
        sourceComponent: Item {
            PdfDocument {
                id: pdf
                source: preview.url
            }
            PdfMultiPageView {
                anchors.fill: parent
                visible: !preview.onePage
                document: pdf
            }
            Loader {
                anchors.fill: parent
                anchors.margins: 8
                active: preview.onePage
                // The first page on white paper, as large as fits.
                sourceComponent: Item {
                    Rectangle {
                        anchors.centerIn: parent
                        width: page.paintedWidth
                        height: page.paintedHeight
                        color: "white"
                        border.width: 1
                        border.color: Qt.rgba(0, 0, 0, 0.12)
                    }
                    PdfPageImage {
                        id: page
                        anchors.fill: parent
                        document: pdf
                        currentFrame: 0
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                        sourceSize: Qt.size(Math.max(1, width * 2), Math.max(1, height * 2))
                    }
                }
            }
        }
    }

    // The words of a text file, on a white page, from its start.
    Rectangle {
        anchors.fill: parent
        visible: preview.kind === "text"
        color: Tokens.dark ? "#1e1e1e" : "white"

        Flickable {
            id: words
            anchors.fill: parent
            anchors.margins: Look.quickLookTextMargin
            clip: true
            contentWidth: width
            contentHeight: page.height
            boundsBehavior: Flickable.StopAtBounds

            Text {
                id: page
                width: words.width
                text: preview.kind === "text" ? FileOps.readText(preview.url) : ""
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                font.family: "monospace"
                font.pixelSize: Look.quickLookTextSize
                color: Tokens.colors.labelsPrimary
            }
        }
    }

    // A film, or a piece of music, that plays; a click plays or pauses it.
    MediaPlayer {
        id: player
        source: preview.kind === "film" || preview.kind === "sound" ? preview.url : ""
        videoOutput: video
        audioOutput: AudioOutput {}
        onSourceChanged: if (preview.autoplay && source.toString() !== "") play()
    }
    VideoOutput {
        id: video
        anchors.fill: parent
        visible: preview.kind === "film"
    }
    // Music: its icon (the album's picture, where there is one) over the controls.
    Image {
        anchors.centerIn: parent
        // In the middle of the room above the controls.
        anchors.verticalCenterOffset: -28
        width: Math.min(parent.width, parent.height) * 0.45
        height: width
        visible: preview.kind === "sound"
        source: visible && preview.item ? (preview.item.thumbnail || Look.icon(preview.item.iconName, preview.item.isDir)) : ""
        sourceSize: Qt.size(width * 2, height * 2)
        fillMode: Image.PreserveAspectFit
    }
    // Play and pause, and how far along it is, along the foot.
    Item {
        visible: preview.kind === "film" || preview.kind === "sound"
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 12
        height: 32

        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: Qt.rgba(0, 0, 0, 0.45)
        }
        Text {
            id: playSign
            x: 14
            anchors.verticalCenter: parent.verticalCenter
            text: player.playbackState === MediaPlayer.PlayingState ? "⏸" : "▶"
            color: "white"
            font.pixelSize: 14
            ActionArea {
                label: player.playbackState === MediaPlayer.PlayingState ? qsTr("Pause") : qsTr("Play")
                anchors.margins: -8
                onClicked: player.playbackState === MediaPlayer.PlayingState ? player.pause() : player.play()
            }
        }
        Rectangle {
            id: track
            x: 40
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - x - 60
            height: 4
            radius: 2
            color: Qt.rgba(1, 1, 1, 0.3)
            Rectangle {
                width: player.duration > 0 ? parent.width * player.position / player.duration : 0
                height: parent.height
                radius: 2
                color: "white"
            }
            MouseArea {
                anchors.fill: parent
                anchors.margins: -8
                onClicked: (event) => {
                    if (player.duration > 0)
                        player.position = player.duration * Math.max(0, Math.min(1, (event.x - 8) / track.width));
                }
            }
        }
        Text {
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            text: {
                const seconds = Math.floor(Math.max(0, player.duration - player.position) / 1000);
                return "-" + Math.floor(seconds / 60) + ":" + String(seconds % 60).padStart(2, "0");
            }
            color: "white"
            font.pixelSize: WindowMetrics.caption
            font.features: { "tnum": 1 }
        }
    }
    // Space and a click on the film itself play and pause it too.
    ActionArea {
        label: player.playbackState === MediaPlayer.PlayingState ? qsTr("Pause") : qsTr("Play")
        enabled: preview.kind === "film"
        z: -1
        onClicked: player.playbackState === MediaPlayer.PlayingState ? player.pause() : player.play()
    }

    // Anything else: its large icon, its name, and what it is.
    Column {
        anchors.centerIn: parent
        visible: preview.kind === "other"
        spacing: 6
        width: Math.min(parent.width - 40, 360)

        Image {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Look.quickLookIcon
            height: width
            source: parent.visible && preview.item ? (preview.item.thumbnail || Look.icon(preview.item.iconName, preview.item.isDir)) : ""
            sourceSize: Qt.size(width * 2, height * 2)
            fillMode: Image.PreserveAspectFit
            asynchronous: true
        }
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WrapAnywhere
            maximumLineCount: 2
            elide: Text.ElideMiddle
            text: preview.item ? preview.item.name : ""
            font.pixelSize: Tokens.title2Regular.pixelSize
            font.weight: Font.DemiBold
            color: Tokens.colors.labelsPrimary
        }
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: !preview.item ? "" : preview.item.isDir ? preview.item.kind
                : preview.item.kind + (preview.item.sizeText ? " – " + preview.item.sizeText : "")
            font.pixelSize: WindowMetrics.body
            color: Tokens.colors.labelsSecondary
        }
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: preview.item && preview.item.modified ? "Modified " + preview.item.modified : ""
            font.pixelSize: WindowMetrics.body
            color: Tokens.colors.labelsSecondary
        }
    }

    // Stops a film or a piece of music (Quick Look closing, another file shown).
    function stop() {
        player.stop();
    }
    // Plays or pauses it (Space in the gallery).
    function togglePlay() {
        if (kind !== "film" && kind !== "sound")
            return false;
        player.playbackState === MediaPlayer.PlayingState ? player.pause() : player.play();
        return true;
    }
}
