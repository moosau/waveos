import QtQuick
import WaveOS.Design
import WaveOSVoiceMemos

// Recording: the whole window, the time it started and
// how long it has gone at the top, the waveform coming in at the red playhead in the middle,
// the whole recording so far in the strip under it, the time large, and along the foot
// Pause (or, paused, Resume) at the left and Done at the right.
Item {
    id: view

    readonly property var levels: VoiceMemos.levels
    // The recorder's own clock: the levels are laid along it, however many came in.
    readonly property real elapsed: VoiceMemos.recordedDuration
    readonly property real levelsPerSecond: levels.length > 10 && elapsed > 500 ? levels.length / (elapsed / 1000) : 25
    property date started: new Date()

    Connections {
        target: VoiceMemos
        function onRecorderChanged() {
            if (VoiceMemos.recording && view.levels.length === 0)
                view.started = new Date();
        }
    }

    WindowMover {
        width: parent.width
        height: Look.toolbarHeight
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 89
        textFormat: Text.StyledText
        text: "<b>" + view.started.toLocaleTimeString(Qt.locale(), Locale.ShortFormat) + "</b>&nbsp;&nbsp;&nbsp;" + Look.clock(VoiceMemos.recordedDuration)
        color: Tokens.colors.labelsSecondary
        font.pixelSize: WindowMetrics.caption
    }

    Waveform {
        id: wave
        y: 135
        width: parent.width
        height: Math.max(160, parent.height - y - Look.underBand + Look.rulerHeight)
        peaks: view.levels
        perSecond: view.levelsPerSecond
        position: view.elapsed
        duration: view.elapsed
        live: true
    }
    Overview {
        id: overview
        x: Look.stripSide
        y: wave.y + wave.height + Look.stripGap
        width: parent.width - 2 * Look.stripSide
        peaks: view.levels
        position: view.elapsed
        duration: Math.max(1, view.elapsed)
        least: Look.stripLeast
    }
    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        y: overview.y + overview.height + Look.timerGap
        text: Look.fine(VoiceMemos.recordedDuration)
        color: Tokens.colors.labelsPrimary
        font.pixelSize: Look.timerSize
        font.weight: Font.Bold
        font.features: { "tnum": 1 }
    }

    GlassButton {
        font.pixelSize: Tokens.title3Regular.pixelSize
        font.weight: Font.Medium
        x: Look.pauseInset
        y: parent.height - Look.controlsFoot - height / 2
        width: Look.pauseWidth
        height: Look.pauseHeight
        symbol: Look.sym(VoiceMemos.paused ? "recents" : "pause")
        symbolSize: Look.pauseSymbol
        tint: Look.red
        text: VoiceMemos.paused ? "Resume" : ""
        onClicked: VoiceMemos.paused ? VoiceMemos.resumeRecording() : VoiceMemos.pauseRecording()
    }
    // Done, on a grey capsule rather than glass.
    Rectangle {
        anchors.fill: done
        radius: height / 2
        color: Tokens.dark ? Look.doneDark : Look.doneLight
    }
    GlassButton {
        id: done
        style: GlassButton.Plain
        font.weight: Font.Medium
        anchors.right: parent.right
        anchors.rightMargin: Look.pauseInset
        y: parent.height - Look.controlsFoot - height / 2
        width: Look.doneWidth
        height: Look.doneHeight
        text: "Done"
        onClicked: VoiceMemos.stopRecording()
    }
}
