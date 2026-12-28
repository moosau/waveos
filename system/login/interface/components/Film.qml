import QtQuick
import QtMultimedia

// A video wallpaper playing, without sound and without end, over its own first frame: the
// still behind it is the caller's, and stays when there is nothing smooth to play. Shared by
// the login and lock screens and the screen saver (shell/CMakeLists.txt takes it from here).
//
// Starting over takes it a moment, and the film is not where it began: before its end it
// dissolves into the still, which is its first frame, and out of it once it plays again.
//
// It watches itself play. Where the computer cannot keep up, for whatever reason, it fades
// to the still rather than go on sticking, and says so (`struggled`).
Item {
    id: film

    // The video's file; none, and nothing plays.
    property string path: ""
    property int fadeTime: 600
    signal struggled
    // Every second while it plays: the frames it was due, those that came, those drawn, and
    // the longest wait between two, in milliseconds.
    signal told(real due, int came, int drawn, int longest)

    property bool gaveUp: false
    readonly property bool wanted: path.length > 0 && !gaveUp && visible

    onPathChanged: gaveUp = false
    onVisibleChanged: if (!visible) gaveUp = false

    MediaPlayer {
        id: player
        source: film.wanted ? encodeURI("file://" + film.path) : ""
        loops: MediaPlayer.Infinite
        videoOutput: output
        onSourceChanged: {
            watch.start();
            if (source.toString().length > 0) {
                play();
            } else {
                stop();
            }
        }
    }
    VideoOutput {
        id: output
        anchors.fill: parent
        fillMode: VideoOutput.PreserveAspectCrop
        // Seen from its first frame on: until then it is empty.
        opacity: film.wanted && watch.seen && !film.ending ? 1 : 0
        Behavior on opacity {
            NumberAnimation { duration: film.fadeTime; easing.type: Easing.InOutQuad }
        }
    }

    // Near its end, until it has begun again.
    property bool ending: false
    Timer {
        interval: 100
        repeat: true
        running: film.wanted && watch.seen
        onRunningChanged: film.ending = false
        onTriggered: {
            const left = player.duration - player.position;
            // A film too short for it just goes round.
            film.ending = player.duration > 8 * film.fadeTime && (left < film.fadeTime + 150 || player.position < 200);
        }
    }

    QtObject {
        id: watch

        property bool seen: false
        property int came: 0
        property int drawn: 0
        property real last: 0
        property int longest: 0
        // The first seconds, while it opens, are not judged.
        property int second: 0
        // Of the last ten seconds, which were bad.
        property var bad: []
        // What each of them was, for the log.
        property var figures: []

        function start() {
            seen = false;
            second = 0;
            bad = [];
            figures = [];
            clear();
            last = 0;
        }
        function clear() {
            came = 0;
            drawn = 0;
            longest = 0;
        }
        function frame() {
            const now = Date.now();
            seen = true;
            came++;
            if (last > 0) {
                longest = Math.max(longest, now - last);
            }
            last = now;
        }
        function judge() {
            const due = Number(player.metaData.value(MediaMetaData.VideoFrameRate)) || 25;
            second++;
            film.told(due, came, drawn, longest);
            // Nothing drawn at all is a screen turned off, not a slow one.
            if (second > 3 && drawn > 1 && !film.ending) {
                // Every other frame drawn is still even; fewer than that is not.
                const slow = came < 0.75 * due || drawn < 0.45 * due || longest > 400;
                bad = bad.concat([slow]).slice(-10);
                figures = figures.concat([came + "/" + drawn + "/" + longest]).slice(-10);
                if (bad.filter(b => b).length >= 4) {
                    console.warn("The video cannot be kept up with (" + due + " frames a second; came/drawn/longest wait: " + figures.join(" ") + "); showing the still.");
                    film.gaveUp = true;
                    film.struggled();
                }
            }
            clear();
        }
    }
    Connections {
        target: output.videoSink
        function onVideoFrameChanged() {
            watch.frame();
        }
    }
    Connections {
        target: film.Window.window
        enabled: film.wanted
        function onFrameSwapped() {
            watch.drawn++;
        }
    }
    Timer {
        interval: 1000
        repeat: true
        running: film.wanted && watch.seen
        onTriggered: watch.judge()
    }
}
