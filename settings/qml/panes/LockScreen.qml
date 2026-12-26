import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSSettings

// Lock Screen, as WaveOS has it: when the display turns off when left alone, on battery
// and on the power adapter, and when the password is asked for after it has. (Sleep is
// Battery's.) The screen locker reads kscreenlockerrc when told to;
// power management reads powerdevilrc. Then whether the login and lock screens show the
// account's picture and name, and a message; and, under When Switching User, the login
// screen's power buttons: these are /etc/sddm/login.conf's, which an administrator changes
// (waveos-login-option).
Pane {
    id: pane
    title: "Lock Screen"

    readonly property string locker: "kscreenlockerrc"
    readonly property string power: "powerdevilrc"
    // What the login screen shows, as /etc/sddm/login.conf has it (read as the pane opens),
    // and changed through waveos-login-option, which asks for an administrator. Each is set
    // here at once, before the helper has written it.
    readonly property string loginConf: prefs.readFile("/etc/sddm/login.conf")
    function loginValue(section, key, fallback) {
        let inside = false;
        let value = fallback;
        for (const line of loginConf.split("\n")) {
            const text = line.trim();
            if (text.startsWith("["))
                inside = text === "[" + section + "]";
            else if (inside && text.startsWith(key) && /^[\w-]+\s*=/.test(text) && text.split("=")[0].trim() === key)
                value = text.substring(text.indexOf("=") + 1).trim().replace(/^"|"$/g, "");
        }
        return value;
    }
    function setLoginOption(option, value) {
        prefs.start("pkexec", ["/usr/libexec/waveos-login-option", option, value]);
    }
    property bool powerButtons: loginValue("LoginScreen.MenuArea.Power", "display", "true") !== "false"
    property bool namePhoto: loginValue("LoginScreen.LoginArea", "show-name-photo", "true") !== "false"
    property bool messageShown: loginValue("LoginScreen.Message", "display", "false") === "true"
    property string message: loginValue("LoginScreen.Message", "text", "")
    // On battery and plugged in, the display and sleep are set alike here, as WaveOS's
    // Lock Screen does.
    readonly property var profiles: ["AC", "Battery", "LowBattery"]
    readonly property bool autolock: prefs.revision >= 0 && prefs.read(locker, "Daemon", "Autolock", true) === true

    function tellLocker() {
        prefs.call("org.freedesktop.ScreenSaver", "/ScreenSaver", "org.kde.screensaver", "configure");
    }
    function powerWrite(group, key, value) {
        for (const profile of profiles)
            prefs.write(power, profile + "/" + group, key, value);
        prefs.call("org.kde.Solid.PowerManagement", "/org/kde/Solid/PowerManagement", "org.kde.Solid.PowerManagement", "refreshStatus");
    }

    // As WaveOS words them: "For 1 minute".
    readonly property var idleChoices: [
        { name: "For 1 minute", value: 60 },
        { name: "For 2 minutes", value: 120 },
        { name: "For 5 minutes", value: 300 },
        { name: "For 10 minutes", value: 600 },
        { name: "For 20 minutes", value: 1200 },
        { name: "For 30 minutes", value: 1800 },
        { name: "For 1 hour", value: 3600 },
        { name: "For 2 hours", value: 7200 },
        { name: "For 3 hours", value: 10800 },
        { name: "Never", value: 0 },
    ]
    // When the display goes off on the power adapter: the screen locks then, as WaveOS's does.
    readonly property int displayOffAdapter: displayOff("AC")
    function displayOff(profile) {
        if (prefs.revision < 0)
            return 600;
        const on = prefs.read(power, profile + "/Display", "TurnOffDisplayWhenIdle", true);
        return on === true ? prefs.read(power, profile + "/Display", "TurnOffDisplayIdleTimeoutSec", 600) : 0;
    }
    function setDisplayOff(profiles, value) {
        for (const profile of profiles) {
            prefs.write(power, profile + "/Display", "TurnOffDisplayWhenIdle", value > 0);
            if (value > 0)
                prefs.write(power, profile + "/Display", "TurnOffDisplayIdleTimeoutSec", value);
        }
        prefs.call("org.kde.Solid.PowerManagement", "/org/kde/Solid/PowerManagement", "org.kde.Solid.PowerManagement", "refreshStatus");
        lockWithDisplay();
    }
    // WaveOS asks for the password a while after the display goes off; the screen locker
    // locks a while after the computer is left alone, and then waits LockGrace before it
    // asks. So it locks when the display goes off, its grace the while chosen; Never
    // does not lock it.
    function lockWithDisplay() {
        const off = displayOff("AC");
        prefs.write(locker, "Daemon", "Timeout", Math.max(1, Math.round((off > 0 ? off : 600) / 60)));
        tellLocker();
    }

    Group {
        Setting {
            visible: battery.present
            title: "Turn display off on battery when inactive"
            Picker {
                choices: pane.idleChoices
                value: pane.displayOff("Battery")
                onChosen: value => pane.setDisplayOff(["Battery", "LowBattery"], value)
            }
        }
        Setting {
            title: battery.present ? "Turn display off on power adapter when inactive" : "Turn display off when inactive"
            Picker {
                choices: pane.idleChoices
                value: pane.displayOffAdapter
                onChosen: value => pane.setDisplayOff(battery.present ? ["AC"] : pane.profiles, value)
            }
        }
        Setting {
            title: "Require password after screen saver begins or display is turned off"
            Picker {
                choices: [
                    { name: "Immediately", value: 0 },
                    { name: "After 5 seconds", value: 5 },
                    { name: "After 1 minute", value: 60 },
                    { name: "After 5 minutes", value: 300 },
                    { name: "After 15 minutes", value: 900 },
                    { name: "After 1 hour", value: 3600 },
                    { name: "After 4 hours", value: 14400 },
                    { name: "After 8 hours", value: 28800 },
                    { name: "Never", value: -1 },
                ]
                value: prefs.revision < 0 ? 5 : !pane.autolock ? -1 : prefs.read(pane.locker, "Daemon", "LockGrace", 5)
                onChosen: value => {
                    prefs.write(pane.locker, "Daemon", "Autolock", value >= 0);
                    prefs.write(pane.locker, "Daemon", "LockOnResume", value >= 0);
                    if (value >= 0)
                        prefs.write(pane.locker, "Daemon", "LockGrace", value);
                    pane.lockWithDisplay();
                }
            }
        }
    }

    Group {
        Setting {
            title: "Show user name and photo"
            Switch {
                controlSize: Look.switchSize
                checked: pane.namePhoto
                onToggled: {
                    pane.namePhoto = checked;
                    pane.setLoginOption("name-photo", checked ? "on" : "off");
                }
            }
        }
        Setting {
            title: "Show message when locked"
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: Tokens.formLooks.trailingSpacing
                Switch {
                    anchors.verticalCenter: parent.verticalCenter
                    controlSize: Look.switchSize
                    checked: pane.messageShown
                    onToggled: {
                        pane.messageShown = checked;
                        pane.setLoginOption("message", checked ? "on" : "off");
                        if (checked && pane.message.length === 0) {
                            messageField.text = "";
                            messageSheet.open();
                        }
                    }
                }
                // After the switch, and only with it on, as WaveOS has it.
                PushButton {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Set…"
                    enabled: pane.messageShown
                    onClicked: {
                        messageField.text = pane.message;
                        messageSheet.open();
                    }
                }
            }
        }
    }

    // Set...: the message, shown above the account on the login and lock screens.
    Sheet {
        id: messageSheet
        parent: T.Overlay.overlay
        width: Look.chooserWidth
        onOpened: messageField.forceActiveFocus()

        contentItem: Column {
            spacing: Tokens.sheetLooks.spacing / 2

            Text {
                text: "Set a message to appear on the lock screen."
                color: Tokens.colors.labelsPrimary
                font: Tokens.headlineRegular
            }
            TextField {
                id: messageField
                width: parent.width
                placeholderText: "Message"
            }
            Row {
                anchors.right: parent.right
                spacing: Tokens.formLooks.trailingSpacing
                PushButton {
                    text: "Cancel"
                    onClicked: messageSheet.close()
                }
                PushButton {
                    style: PushButton.Preferred
                    text: "Done"
                    onClicked: {
                        pane.message = messageField.text.trim();
                        // The text, and shown with it, in one ask of the helper.
                        if (pane.message.length > 0)
                            pane.messageShown = true;
                        prefs.start("pkexec", ["/usr/libexec/waveos-login-option", "message-text", pane.message, "message", pane.messageShown ? "on" : "off"]);
                        messageSheet.close();
                    }
                }
            }
        }
    }

    Group {
        title: "When Switching User"
        Setting {
            title: "Show the Sleep, Restart, and Shut Down buttons"
            Switch {
                controlSize: Look.switchSize
                checked: pane.powerButtons
                onToggled: {
                    pane.powerButtons = checked;
                    pane.setLoginOption("power", checked ? "on" : "off");
                }
            }
        }
    }

    Footer {
        help: "The display turns off when the computer is left alone for the time chosen, on battery and on the power adapter apart. The screen then locks, and asks for your password after the while chosen, or straight away. Press ⌃⌥Q to lock it at any time."

        PushButton {
            text: "Accessibility Options…"
            onClicked: pane.openPane("Accessibility")
        }
    }
}
