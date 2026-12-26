import QtQuick
import org.kde.layershell as LayerShell
import WaveOS.Design as D
import WaveOSShell

// Asks for the password of a Wi-Fi network and joins it: one panel in the middle of the
// screen, over everything. It stays up while the password is tried, and says so if it
// was not taken. For a network that does not show itself, the name is typed too.
Alert {
    id: dialog

    // The network being asked about; none, and the dialog is away.
    property string name: ""
    // Why it is asking again, if it is.
    property string trouble: ""
    // The name is typed in too: a network that does not appear in a scan.
    property bool other: false
    // Whether the network hides itself (only with other).
    property bool hidden: true

    readonly property bool trying: {
        const target = other ? nameField.text.trim() : name;
        return target.length > 0 && network.joining === target;
    }
    readonly property string targetName: other ? nameField.text.trim() : name
    // There is enough to try: a name, and for a network that was seen, a password.
    readonly property bool ready: !trying && (other ? targetName.length > 0 : field.text.length > 0)

    function ask(wifi, why) {
        other = false;
        hidden = false;
        trouble = why ?? "";
        name = wifi;
    }
    function askOther() {
        other = true;
        hidden = true;
        trouble = "";
        name = "other";
    }
    function done() {
        name = "";
    }
    function join() {
        if (trying) {
            return;
        }
        const wifi = targetName;
        if (wifi.length === 0) {
            return;
        }
        // An open network needs no password; a secure one does.
        if (!other && field.text.length === 0) {
            return;
        }
        trouble = "";
        if (other && hidden) {
            network.joinHidden(wifi, field.text);
        } else {
            network.join(wifi, field.text);
        }
    }

    shown: name.length > 0
    title: "Wi-Fi Password"

    // The only thing typing goes to while it is up.
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityExclusive

    onRaised: {
        field.clear();
        nameField.clear();
        requestActivate();
        if (other) {
            nameField.forceActiveFocus();
        } else {
            field.forceActiveFocus();
        }
    }
    // What it said is kept until it is out of sight, so that it does not change as it
    // fades away.
    onLowered: {
        if (name.length > 0) {
            return;
        }
        trouble = "";
        other = false;
        hidden = true;
        nameField.clear();
        field.clear();
    }

    Connections {
        target: network
        function onJoined(joinedName) {
            if (joinedName === dialog.targetName || (!dialog.other && joinedName === dialog.name)) {
                dialog.done();
            }
        }
        function onJoinFailed(failedName, passwordWanted, why) {
            if (failedName !== dialog.targetName && (dialog.other || failedName !== dialog.name)) {
                return;
            }
            dialog.trouble = passwordWanted ? "That password was not accepted." : "Could not join this network.";
            field.selectAll();
            field.forceActiveFocus();
        }
    }

    AlertMark {
        Sign {
            anchors.centerIn: parent
            icon: "network-wireless-signal-excellent-symbolic"
            ink: D.Tokens.colors.labelsWhite
            size: Math.round(parent.width * 0.62)
        }
    }

    Alert.Words {
        Alert.Heading {
            text: dialog.other ? "Join a network" : ("“" + dialog.name + "” needs a password")
        }
        Alert.Message {
            text: dialog.trying ? "Joining…"
                : dialog.trouble.length > 0 ? dialog.trouble
                : dialog.other ? "Name the network, and its password if it has one."
                : "It is kept, and not asked for again."
            color: dialog.trouble.length > 0 && !dialog.trying ? D.Tokens.colors.accentsRed : D.Tokens.colors.labelsPrimary
        }
    }

    Column {
        width: parent.width
        spacing: D.Tokens.alertLooks.stackedSpacing

        D.TextField {
            id: nameField
            visible: dialog.other
            width: parent.width
            windowActive: true
            placeholderText: "Network name"
            enabled: !dialog.trying
            onAccepted: field.forceActiveFocus()
            Keys.onEscapePressed: dialog.done()
        }

        D.TextField {
            id: field
            width: parent.width
            windowActive: true
            placeholderText: dialog.other ? "Password (optional)" : "Password"
            // Room at the end for the word that shows or hides it.
            rightPadding: reveal.width + 2 * leftPadding
            echoMode: reveal.checked ? TextInput.Normal : TextInput.Password
            // The dot, from the font the system keeps for it (system/password-dots).
            passwordCharacter: "●"
            font.family: reveal.checked ? Qt.application.font.family : "WaveOS Password Dots"
            enabled: !dialog.trying
            onAccepted: dialog.join()
            Keys.onEscapePressed: dialog.done()

            // Show or hide what was typed.
            Text {
                id: reveal
                property bool checked: false
                anchors {
                    right: parent.right
                    rightMargin: field.leftPadding
                    verticalCenter: parent.verticalCenter
                }
                text: checked ? "Hide" : "Show"
                color: D.Tokens.colors.accentLabel
                font: D.Tokens.subheadlineRegular
                TapHandler {
                    onTapped: reveal.checked = !reveal.checked
                }
            }
        }

        Item {
            visible: dialog.other
            x: D.Tokens.alertLooks.textPadding[3]
            width: parent.width - D.Tokens.alertLooks.textPadding[3] - D.Tokens.alertLooks.textPadding[1]
            height: hiddenSwitch.height + 2 * D.Tokens.alertLooks.stackedSpacing

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "Hidden network"
                color: D.Tokens.colors.labelsPrimary
                font: D.Tokens.bodyRegular
            }
            D.Switch {
                id: hiddenSwitch
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                controlSize: D.Design.Mini
                windowActive: true
                checked: dialog.hidden
                onToggled: {
                    dialog.hidden = hiddenSwitch.checked;
                    hiddenSwitch.checked = Qt.binding(() => dialog.hidden);
                }
            }
        }
    }

    Alert.Buttons {
        id: buttonRow

        Alert.Button {
            width: buttonRow.each
            text: "Cancel"
            onClicked: dialog.done()
        }
        Alert.Button {
            width: buttonRow.each
            primary: true
            enabled: dialog.ready
            text: "Join"
            onClicked: dialog.join()
        }
    }
}
