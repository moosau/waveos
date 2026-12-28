import QtQuick
import WaveOS.Design
import WaveOSDiskUtility

// First Aid, as Disk Utility runs it: it asks first, then checks the volume's file system
// and repairs it if it is not sound, and says what it found. A file system can only be
// checked while it is not in use, so a mounted volume is unmounted for the check and
// mounted again after it, as any check of a volume in use does.
Item {
    id: aid

    required property var host
    property string path: ""
    property string name: ""
    property bool wasMounted: false
    property string state: ""
    property string outcome: ""

    function ask() {
        path = host.selected;
        name = host.info.name || "";
        question.open();
    }
    function start() {
        wasMounted = host.info.mounted === true;
        outcome = "";
        progress.open();
        if (wasMounted) {
            state = "unmount";
            disks.unmount(path);
        } else {
            state = "check";
            disks.check(path);
        }
    }
    function finish(text, ok) {
        outcome = text;
        if (wasMounted) {
            state = "remount";
            disks.mount(path);
        } else {
            done(ok);
        }
    }
    function done(ok) {
        state = "";
        progress.close();
        result.title = ok ? "First Aid process has completed." : "First Aid found corruption that needs to be repaired.";
        result.message = outcome;
        result.open();
    }
    // Each step's answer, as the window passes them on.
    function finishedStep(operation, p, ok, message) {
        if (p !== path || state === "") {
            return;
        }
        if (state === "unmount" && operation === "unmount") {
            if (!ok) {
                state = "";
                progress.close();
                host.report("First Aid couldn't check “" + name + "”.", "The volume couldn't be unmounted"
                            + (message ? ": " + message : "."));
                return;
            }
            state = "check";
            disks.check(path);
        } else if (state === "check" && operation === "check") {
            if (!ok) {
                finish("The volume couldn't be checked: " + message, false);
            } else if (message === "true") {
                finish("The volume “" + name + "” appears to be OK.", true);
            } else {
                state = "repair";
                disks.repair(path);
            }
        } else if (state === "repair" && operation === "repair") {
            if (ok && message === "true") {
                finish("The volume “" + name + "” was found corrupt and has been repaired.", true);
            } else {
                finish("The volume “" + name + "” could not be repaired" + (message && message !== "false" ? ": " + message : ".")
                       + " Back up as much of its data as possible, then erase it.", false);
            }
        } else if (state === "remount" && operation === "mount") {
            done(outcome.indexOf("could not") < 0 && outcome.indexOf("couldn't") < 0);
        }
    }

    Alert {
        id: question
        parent: aid.parent
        title: "Would you like to run First Aid on “" + aid.name + "”?"
        message: "First Aid will check the volume for errors. It will then repair the volume if necessary."
                 + (aid.host.info.mounted ? " The volume will be unmounted while it is checked, and mounted again after." : "")
        buttons: ["Run", "Cancel"]
        defaultButton: 0
        onButtonClicked: index => {
            if (index === 0) {
                aid.start();
            }
        }
    }
    Sheet {
        id: progress
        parent: aid.parent
        persistent: true
        width: 380
        Column {
            width: parent.width
            spacing: 12
            Text {
                text: "Running First Aid on “" + aid.name + "”…"
                font.pixelSize: WindowMetrics.body
                font.weight: Font.Bold
                color: Tokens.colors.labelsPrimary
            }
            ProgressBar {
                width: parent.width
                indeterminate: true
            }
            Text {
                text: aid.state === "unmount" ? "Unmounting the volume…" : aid.state === "check" ? "Checking the file system…"
                    : aid.state === "repair" ? "Repairing the file system…" : "Mounting the volume…"
                font.pixelSize: Tokens.calloutRegular.pixelSize
                color: Tokens.colors.labelsSecondary
            }
        }
    }
    Alert {
        id: result
        parent: aid.parent
        buttons: ["Done"]
    }
}
