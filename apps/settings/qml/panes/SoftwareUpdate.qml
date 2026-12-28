import QtQuick
import WaveOS.Design
import WaveOSSettings

// Software Update, as WaveOS's: where WaveOS's updates stand, always, whatever was put
// off or hidden in the shell's dialog. A box at the top says it: a newer release with
// Update Now, its notes and how long it takes; an update going on, with its bar and the
// time left; one installed, with Restart Now; or that WaveOS is up to date, with Check for
// Update. Under it, what is installed and how updates are looked for.
//
// The update and the check are the updater's (updater/ in the repository); `updates`
// reads what they leave behind, the same as the shell's dialog does.
Pane {
    id: pane
    title: "Software Update"

    readonly property bool working: updates.status === "running"
    readonly property bool finished: updates.status === "done"
    readonly property bool broke: updates.status === "failed"
    readonly property bool offering: updates.available && !working && !finished
    readonly property string release: "WaveOS " + updates.version
    // The update was put off to a time chosen with Update Tonight: when, in words.
    readonly property bool scheduled: offering && updates.scheduledAt > 0
    readonly property string scheduledWords: {
        if (updates.scheduledAt <= 0)
            return "";
        const at = new Date(updates.scheduledAt * 1000);
        const today = new Date();
        today.setHours(0, 0, 0, 0);
        const days = Math.round((new Date(at.getFullYear(), at.getMonth(), at.getDate()) - today) / 86400000);
        const day = days === 0 ? "today" : days === 1 ? "tomorrow" : "on " + Qt.formatDate(at, "dddd, d MMMM");
        return day + " at " + at.toLocaleTimeString(Qt.locale(), Locale.ShortFormat);
    }
    // Under the release's name, as WaveOS puts its version and size there: the version
    // and the day it was published.
    readonly property string releaseLine: {
        const day = new Date(updates.released);
        return isNaN(day.getTime()) ? updates.version
            : updates.version + " — " + Qt.formatDate(day, "d MMMM yyyy");
    }

    // The release's notes, which are written in Markdown, as lines to set one under
    // another: [{kind: "heading" | "entry" | "text", mark, text}].
    readonly property var noteLines: {
        const styled = words => words.replace(/&/g, "&amp;").replace(/</g, "&lt;")
            .replace(/\*\*(.+?)\*\*/g, "<b>$1</b>").replace(/__(.+?)__/g, "<b>$1</b>")
            .replace(/`([^`]+)`/g, "$1").replace(/\[([^\]]+)\]\([^)]*\)/g, "$1");
        const lines = [];
        for (const raw of updates.notes.split("\n")) {
            const line = raw.trim();
            if (line.length === 0)
                continue;
            const heading = line.match(/^#{1,6}\s+(.*)$/);
            const entry = line.match(/^[-*+]\s+(.*)$/);
            const numbered = line.match(/^(\d+)[.)]\s+(.*)$/);
            if (heading)
                lines.push({kind: "heading", mark: "", text: styled(heading[1])});
            else if (entry)
                lines.push({kind: "entry", mark: "•", text: styled(entry[1])});
            else if (numbered)
                lines.push({kind: "entry", mark: numbered[1] + ".", text: styled(numbered[2])});
            else
                lines.push({kind: "text", mark: "", text: styled(line)});
        }
        return lines;
    }

    // What the box's first line says, and the smaller line under it.
    readonly property string heading: working ? "Updating " + release + "…"
        : finished ? release + " Is Installed"
        : offering ? release
        : !updates.canCheck ? "Updates Are Not Set Up"
        : updates.checkFailed && !updates.checking ? "Could not check for updates."
        : "WaveOS is up to date."
    readonly property string subheading: {
        if (working) {
            const stage = updates.detail.length > 0 ? updates.detail.charAt(0).toUpperCase() + updates.detail.slice(1) : "Starting";
            const left = updates.minutesLeft;
            return left < 0 ? stage
                : left === 1 ? stage + " — about a minute remaining"
                : stage + " — about " + left + " minutes remaining";
        }
        if (finished)
            return "Restart to finish updating.";
        if (offering)
            return broke ? "The last try did not finish: " + updates.detail
                : scheduled ? "Updates " + scheduledWords + ", then restarts."
                : pane.releaseLine;
        if (updates.checking)
            return "Checking for updates…";
        if (!updates.canCheck)
            return "This computer has no token to fetch WaveOS's releases with.";
        const installed = updates.installed.length > 0 ? "WaveOS " + updates.installed : "";
        if (updates.checkFailed)
            return (installed.length > 0 ? installed + " — " : "") + "check the network and try again later.";
        return installed;
    }

    Group {
        // The release, or WaveOS itself: its picture, what it says, and what can be done.
        Item {
            id: header
            width: parent.width
            height: Math.max(picture.height, words.implicitHeight, buttons.height) + 2 * Look.updatePadding

            // A release is WaveOS's mark on a disc of the accent, as WaveOS shows its own
            // picture; up to date, the kit's green tile with a tick.
            Item {
                id: picture
                anchors.verticalCenter: parent.verticalCenter
                width: Tokens.formLooks.icons.large.size
                height: width

                Rectangle {
                    anchors.fill: parent
                    visible: pane.offering || pane.working || pane.finished
                    radius: width / 2
                    gradient: Gradient {
                        GradientStop { position: 0; color: Qt.lighter(Tokens.colors.accent, 1.25) }
                        GradientStop { position: 1; color: Tokens.colors.accent }
                    }

                    WaveOSMark {
                        anchors.centerIn: parent
                        width: parent.width * 0.6
                        height: width
                        color: Tokens.colors.labelsWhite
                    }
                }
                AccessoryIcon {
                    anchors.fill: parent
                    visible: !(pane.offering || pane.working || pane.finished)
                    size: AccessoryIcon.Large
                    readonly property bool sure: updates.canCheck && (!updates.checkFailed || updates.checking)
                    colorName: sure ? "accentsGreen" : "graysGray"
                    source: "image://icon/" + (sure ? "checkmark-symbolic"
                                               : updates.canCheck ? "network-offline-symbolic"
                                               : "help-about-symbolic")
                }
            }

            Column {
                id: words
                anchors {
                    left: picture.right
                    leftMargin: Tokens.formLooks.leadingSpacing
                    right: buttons.left
                    rightMargin: Tokens.formLooks.rowSpacing
                    verticalCenter: parent.verticalCenter
                }
                spacing: Tokens.formLooks.titleSpacing

                Text {
                    width: parent.width
                    text: pane.heading
                    elide: Text.ElideRight
                    color: Tokens.colors.labelsPrimary
                    font: Tokens.bodyRegular
                }
                // An update going on: its bar, the stages done of install.sh's, or going
                // without end until there is something to go by.
                Item {
                    visible: pane.working
                    width: parent.width
                    height: bar.height + 2 * Look.updateBarGap

                    ProgressBar {
                        id: bar
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        indeterminate: updates.progress < 0
                        value: Math.max(0, updates.progress)
                    }
                }
                Text {
                    width: parent.width
                    visible: text.length > 0
                    text: pane.subheading
                    wrapMode: Text.Wrap
                    maximumLineCount: 3
                    elide: Text.ElideRight
                    color: Tokens.colors[Tokens.formLooks.subtitle[0]]
                    font.pixelSize: Tokens.formLooks.subtitleFont.size
                    font.weight: Tokens.formLooks.subtitleFont.weight
                }
            }

            Row {
                id: buttons
                anchors {
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                }
                spacing: Tokens.formLooks.trailingSpacing

                // WaveOS's two: put the update off to a time (Update Tonight's sheet), or
                // update now. Put off, the first takes that back.
                PushButton {
                    visible: pane.offering && !pane.broke
                    text: pane.scheduled ? "Cancel Schedule" : "Update Tonight"
                    onClicked: pane.scheduled ? updates.unschedule() : tonight.ask()
                }
                PushButton {
                    visible: pane.offering
                    text: pane.broke ? "Try Again" : "Update Now"
                    onClicked: updates.accept()
                }
                PushButton {
                    visible: pane.finished
                    text: "Restart Now"
                    onClicked: updates.restart()
                }
                // Up to date: look again now rather than at the daily check.
                PushButton {
                    visible: !pane.offering && !pane.working && !pane.finished && updates.canCheck
                    enabled: !updates.checking
                    text: "Check for Update"
                    onClicked: updates.check()
                }
            }
        }

        // What the release says about itself, under a hairline.
        Column {
            visible: pane.offering && pane.noteLines.length > 0
            width: parent.width

            Rectangle {
                width: parent.width
                height: Tokens.formLooks.dividerWidth
                color: Tokens.colors[Tokens.formLooks.divider[0]]
            }
            Column {
                width: parent.width
                topPadding: Look.updateNotesPadding
                bottomPadding: Look.updateNotesPadding
                spacing: Look.updateNotesSpacing

                Repeater {
                    model: pane.noteLines

                    delegate: Item {
                        id: line
                        required property int index
                        required property var modelData
                        readonly property bool entry: modelData.kind === "entry"

                        width: parent.width
                        height: noteText.implicitHeight

                        Text {
                            visible: line.entry
                            width: Look.updateNotesIndent
                            text: line.modelData.mark
                            color: Tokens.colors.labelsSecondary
                            font: Tokens.bodyRegular
                        }
                        Text {
                            id: noteText
                            x: line.entry ? Look.updateNotesIndent : 0
                            width: parent.width - x
                            wrapMode: Text.WordWrap
                            textFormat: Text.StyledText
                            text: line.modelData.text
                            color: line.modelData.kind === "heading" ? Tokens.colors.labelsPrimary : Tokens.colors.labelsSecondary
                            font.pixelSize: Tokens.bodyRegular.pixelSize
                            font.weight: line.modelData.kind === "heading" ? Tokens.bodyEmphasized.weight : Tokens.bodyRegular.weight
                        }
                    }
                }
            }
        }

        // How long it takes, under a hairline, as WaveOS says it under its notes.
        Column {
            visible: pane.offering
            width: parent.width

            Rectangle {
                width: parent.width
                height: Tokens.formLooks.dividerWidth
                color: Tokens.colors[Tokens.formLooks.divider[0]]
            }
            Text {
                width: parent.width
                topPadding: Look.updateNotesPadding
                bottomPadding: Look.updateNotesPadding
                wrapMode: Text.Wrap
                text: pane.scheduled
                    ? "This update installs " + pane.scheduledWords + " in the background, usually in a few minutes, and your computer restarts when it is done. Leave it plugged in."
                    : "Once downloaded, this update installs in the background, usually in a few minutes. You can keep using your computer while it does."
                color: Tokens.colors.labelsSecondary
                font: Tokens.bodyRegular
            }
        }
    }

    Group {
        // The heading of the box names what is installed when it is up to date.
        Setting {
            visible: pane.offering || pane.working || pane.finished
            title: "Installed"
            value: updates.installed.length > 0 ? "WaveOS " + updates.installed : "Unknown"
        }
        Setting {
            title: "Automatic Updates"
            value: updates.canCheck ? "Checks Daily" : "Off"
        }
    }

    Group {
        Text {
            width: parent.width
            topPadding: Look.updateNotesPadding
            bottomPadding: Look.updateNotesPadding
            wrapMode: Text.Wrap
            text: "WaveOS updates by building each release from its source, the way it was first installed. Your files, apps and settings are kept."
            color: Tokens.colors.labelsSecondary
            font: Tokens.bodyRegular
        }
    }

    UpdateTonight {
        id: tonight
    }
}
