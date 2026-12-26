import QtQuick
import org.kde.layershell as LayerShell
import WaveOS.Design as D
import WaveOSShell

// Asks before the computer shuts down or restarts, or the account logs out, in WaveOS's words.
// Left alone it goes ahead by itself after a minute. The power button's question has no such
// minute, and Restart and Sleep beside Shut Down.
Alert {
    id: dialog

    // What is being asked (Leaving). Kept while the dialog fades away.
    property string what: "shutdown"
    readonly property bool all: what === "power"
    // Seconds left before it goes ahead.
    property int left: Look.leaveSeconds

    readonly property string action: what === "logout" ? "Log Out" : what === "restart" ? "Restart" : "Shut Down"
    readonly property string timeLeft: left === 1 ? "1 second" : left + " seconds"

    function proceed() {
        if (what === "logout") {
            leaving.logOut();
        } else if (what === "restart") {
            leaving.restart();
        } else {
            leaving.shutDown();
        }
    }

    Connections {
        target: leaving
        function onAskingChanged() {
            if (leaving.asking.length > 0) {
                dialog.what = leaving.asking;
                dialog.left = Look.leaveSeconds;
                dialog.shown = true;
            } else {
                dialog.shown = false;
            }
        }
    }

    title: action
    panelWidth: all ? Look.leaveWideWidth : D.Tokens.alertLooks.width

    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityExclusive
    onRaised: {
        requestActivate();
        goButton.forceActiveFocus();
    }

    Shortcut {
        sequence: "Escape"
        onActivated: leaving.cancel()
    }
    Timer {
        interval: 1000
        repeat: true
        // Only in front, where it can be read and answered: never out of sight.
        running: dialog.shown && dialog.active && !dialog.all
        onTriggered: {
            dialog.left--;
            if (dialog.left <= 0) {
                dialog.proceed();
            }
        }
    }

    AlertMark {
        PowerSign {
            anchors.centerIn: parent
            width: parent.width * 0.52
            height: width
            color: D.Tokens.colors.labelsWhite
        }
    }

    Alert.Words {
        Alert.Heading {
            text: dialog.what === "logout" ? "Are you sure you want to quit all applications and log out now?"
                : dialog.what === "restart" ? "Are you sure you want to restart your computer now?"
                : "Are you sure you want to shut down your computer now?"
        }
        Alert.Message {
            visible: !dialog.all
            text: dialog.what === "logout" ? "If you do nothing, you will be logged out automatically in " + dialog.timeLeft + "."
                : dialog.what === "restart" ? "If you do nothing, the computer will restart automatically in " + dialog.timeLeft + "."
                : "If you do nothing, the computer will shut down automatically in " + dialog.timeLeft + "."
        }
        Alert.Message {
            visible: leaving.others > 0 && dialog.what !== "logout"
            text: leaving.others === 1 ? "Another user is logged in, and may lose unsaved work."
                : leaving.others + " other users are logged in, and may lose unsaved work."
        }
        D.CheckBox {
            visible: !dialog.all
            text: "Reopen windows when logging back in"
            controlSize: D.Design.Small
            windowActive: true
            checked: leaving.reopen
            onToggled: leaving.reopen = checked
        }
    }

    Alert.Buttons {
        id: choices

        Alert.Button {
            visible: dialog.all
            width: choices.each
            text: "Restart"
            onClicked: leaving.restart()
        }
        Alert.Button {
            visible: dialog.all
            width: choices.each
            text: "Sleep"
            onClicked: {
                leaving.cancel();
                machine.sleep();
            }
        }
        Alert.Button {
            width: choices.each
            text: "Cancel"
            onClicked: leaving.cancel()
        }
        Alert.Button {
            id: goButton
            width: choices.each
            primary: true
            text: dialog.action
            onClicked: dialog.proceed()
            Keys.onReturnPressed: dialog.proceed()
            Keys.onEnterPressed: dialog.proceed()
        }
    }
}
