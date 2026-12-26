import QtQuick
import QtQuick.Templates as T
import org.kde.layershell as LayerShell
import WaveOS.Design as D
import WaveOSShell

// The dialog that offers a newer release of WaveOS when one has been found, and then tells
// how the update is going: one panel in the middle of the screen, over everything.
Alert {
    id: dialog

    readonly property bool working: updates.state === "running"
    readonly property bool finished: updates.state === "done"
    readonly property bool broke: updates.state === "failed"
    // Put out of sight while the update goes on; it comes back when that ends. Settings'
    // Software Update shows how it is going all the while.
    property bool hidden: false
    onWorkingChanged: if (!working) hidden = false

    // What the release says about itself, when it says anything.
    readonly property bool withNotes: updates.offered && updates.notes.length > 0

    // Wider with notes to read. Kept as it was while the dialog fades away, when there
    // is nothing left to say, so that the panel does not jump as it goes.
    readonly property bool saying: updates.offered || working || finished || broke
    readonly property int wantedWidth: withNotes ? Look.dialogWideWidth : D.Tokens.alertLooks.width
    // Whichever of the two changes last finds the other already changed.
    onWantedWidthChanged: if (saying) panelWidth = wantedWidth
    onSayingChanged: if (saying) panelWidth = wantedWidth
    Component.onCompleted: panelWidth = wantedWidth

    // The notes, which are written in Markdown, as lines to set one under another:
    // [{kind: "heading" | "entry" | "text", mark, text}]. A heading is set no larger
    // than the dialog's own title, whatever its level.
    readonly property var noteLines: {
        const styled = words => words.replace(/&/g, "&amp;").replace(/</g, "&lt;")
            .replace(/\*\*(.+?)\*\*/g, "<b>$1</b>").replace(/__(.+?)__/g, "<b>$1</b>")
            .replace(/`([^`]+)`/g, "$1").replace(/\[([^\]]+)\]\([^)]*\)/g, "$1");
        const lines = [];
        for (const raw of updates.notes.split("\n")) {
            const line = raw.trim();
            if (line.length === 0) {
                continue;
            }
            const heading = line.match(/^#{1,6}\s+(.*)$/);
            const entry = line.match(/^[-*+]\s+(.*)$/);
            const numbered = line.match(/^(\d+)[.)]\s+(.*)$/);
            if (heading) {
                lines.push({kind: "heading", mark: "", text: styled(heading[1])});
            } else if (entry) {
                lines.push({kind: "entry", mark: "•", text: styled(entry[1])});
            } else if (numbered) {
                lines.push({kind: "entry", mark: numbered[1] + ".", text: styled(numbered[2])});
            } else {
                lines.push({kind: "text", mark: "", text: styled(line)});
            }
        }
        return lines;
    }

    shown: saying && !hidden
    title: "Software Update"

    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone

    // WaveOS's mark, on a tile of the accent colour.
    AlertMark {
        WaveOSMark {
            anchors.centerIn: parent
            width: parent.width * 0.56
            height: width
            color: D.Tokens.colors.labelsWhite
        }
    }

    Alert.Words {
        Alert.Heading {
            text: dialog.working ? "Updating WaveOS"
                : dialog.finished ? "WaveOS Is Updated"
                : dialog.broke ? "The Update Did Not Finish"
                : "WaveOS " + updates.version + " Is Available"
        }
        Alert.Message {
            text: dialog.working ? "This usually takes a few minutes. You can keep using your computer, and see how it is going in Settings, under Software Update."
                : dialog.finished ? "Restart to start using the new version."
                : dialog.broke ? updates.detail
                : "Updating usually takes a few minutes, in the background. You can keep using your computer while it does, or update later from Settings, under Software Update."
        }
    }

    // What the release says about itself: a box set into the panel, which scrolls when
    // there is more than it holds.
    D.SquircleRect {
        visible: dialog.withNotes
        width: parent.width
        height: Math.min(notes.implicitHeight + 2 * Look.dialogNotesPadding, Look.dialogNotesHeight)
        // Its corners share their centre with the panel's.
        radius: Math.max(0, D.Tokens.alertLooks.radius - D.Tokens.alertLooks.padding[3])
        color: D.Tokens.colors.fillsVibrantSecondaryAlpha
        border.width: 1
        border.color: D.Tokens.colors.labelsQuaternary

        Flickable {
            anchors.fill: parent
            anchors.margins: Look.dialogNotesPadding
            contentHeight: notes.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            T.ScrollBar.vertical: D.ScrollBar { windowActive: true }

            Column {
                id: notes
                width: parent.width - Look.dialogNotesPadding
                spacing: Look.dialogNotesSpacing

                Repeater {
                    model: dialog.noteLines

                    delegate: Item {
                        id: line
                        required property int index
                        required property var modelData
                        readonly property bool heading: modelData.kind === "heading"
                        readonly property bool entry: modelData.kind === "entry"

                        width: notes.width
                        height: words.y + words.implicitHeight

                        Text {
                            visible: line.entry
                            y: words.y
                            width: Look.dialogNotesIndent
                            horizontalAlignment: Text.AlignHCenter
                            text: line.modelData.mark
                            color: D.Tokens.colors.labelsPrimary
                            font: D.Tokens.calloutRegular
                        }
                        Text {
                            id: words
                            x: line.entry ? Look.dialogNotesIndent : 0
                            y: line.heading && line.index > 0 ? Look.dialogNotesHeadingGap : 0
                            width: parent.width - x
                            wrapMode: Text.WordWrap
                            textFormat: Text.StyledText
                            text: line.modelData.text
                            color: D.Tokens.colors.labelsPrimary
                            font.pixelSize: line.heading ? D.Tokens.alertLooks.titleFont.size : D.Tokens.calloutRegular.pixelSize
                            font.weight: line.heading ? D.Tokens.alertLooks.titleFont.weight : D.Tokens.calloutRegular.weight
                        }
                    }
                }
            }
        }
    }

    // Where the update has got to: the design's progress bar, filled by the stages of
    // install.sh that are done, or going without end until the first is counted.
    Alert.Words {
        visible: dialog.working

        D.ProgressBar {
            width: parent.width - parent.leftPadding - parent.rightPadding
            indeterminate: updates.progress < 0
            value: Math.max(0, updates.progress)
            windowActive: true
        }
        Text {
            width: parent.width - parent.leftPadding - parent.rightPadding
            elide: Text.ElideRight
            text: updates.detail.length > 0 ? "Now: " + updates.detail : "Starting"
            color: D.Tokens.colors.labelsSecondary
            font: D.Tokens.subheadlineRegular
        }
    }

    Alert.Buttons {
        id: buttonRow

        Alert.Button {
            visible: updates.offered
            width: buttonRow.each
            text: "Later"
            onClicked: updates.later()
        }
        Alert.Button {
            visible: updates.offered
            width: buttonRow.each
            primary: true
            text: "Update Now"
            onClicked: updates.accept()
        }
        Alert.Button {
            visible: dialog.working
            width: buttonRow.each
            text: "Hide"
            onClicked: dialog.hidden = true
        }
        Alert.Button {
            visible: dialog.finished || dialog.broke
            width: buttonRow.each
            text: dialog.finished ? "Later" : "Close"
            onClicked: updates.acknowledge()
        }
        Alert.Button {
            visible: dialog.finished
            width: buttonRow.each
            primary: true
            text: "Restart Now"
            onClicked: updates.restart()
        }
    }
}
