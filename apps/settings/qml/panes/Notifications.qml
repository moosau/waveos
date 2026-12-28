import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSSettings

// Notifications: where and for how long notifications show, and, for each app that has
// sent some, whether its notifications show at all. Do Not Disturb is Focus's. The desktop's notification service reads plasmanotifyrc as it changes.
Pane {
    id: pane
    title: "Notifications"

    readonly property string file: "plasmanotifyrc"
    // Groups named with @ are the notification service's own ("@other"), not apps.
    readonly property var apps: prefs.revision >= 0 ? prefs.groups(file, "Applications").filter(name => !name.startsWith("@")) : []

    // As WaveOS opens Notifications: its icon, its name and what it is for, in a box at
    // the top.
    Group {
        PaneHeader {
            title: "Notifications"
            description: "Customise when and how notifications appear, if they play a sound, and which apps can send them."
            iconSource: "qrc:/symbols/pane-notifications.svg"
            iconColorName: "accentsRed"
        }
    }


    // Notification Center, as WaveOS heads it, and when notifications are shown, worded
    // as its "Show Notifications:" rows are.
    Column {
        width: parent.width
        topPadding: Look.headingSpace
        spacing: Look.headingBelow

        Column {
            width: parent.width
            spacing: Tokens.formLooks.titleSpacing

            Text {
                leftPadding: Tokens.formLooks.groupPadding[3]
                text: "Notification Center"
                color: Tokens.colors.labelsPrimary
                font: Tokens.headlineRegular
            }
            Note {
                text: "Notification Center shows your notifications in the top-right corner of your screen. You can show and hide Notification Center by clicking the clock in the menu bar."
            }
        }

        Group {
            Setting {
                title: "Show previews"
                Picker {
                    choices: [{ name: "Always", value: "always" }, { name: "When Unlocked", value: "unlocked" }, { name: "Never", value: "never" }]
                    value: prefs.revision >= 0 ? String(prefs.read(ShellSettings.file, ShellSettings.previewGroup, ShellSettings.previewKey, ShellSettings.previewDefault)) : "unlocked"
                    onChosen: value => prefs.write(ShellSettings.file, ShellSettings.previewGroup, ShellSettings.previewKey, value)
                }
            }
            Setting {
                title: "Show Notifications:"
            }
            Setting {
                x: Look.subRowInset
                width: parent.width - x
                title: "when mirroring or sharing the display"
                Picker {
                    choices: [{ name: "Notifications Off", value: true }, { name: "Notifications On", value: false }]
                    value: prefs.revision >= 0 && prefs.read(pane.file, "DoNotDisturb", "WhenScreensMirrored", true) === true
                    onChosen: value => prefs.write(pane.file, "DoNotDisturb", "WhenScreensMirrored", value)
                }
            }
            Setting {
                x: Look.subRowInset
                width: parent.width - x
                title: "when an app is full screen"
                Picker {
                    choices: [{ name: "Notifications Off", value: true }, { name: "Notifications On", value: false }]
                    value: prefs.revision >= 0 && prefs.read(pane.file, "DoNotDisturb", "WhenFullscreen", true) === true
                    onChosen: value => prefs.write(pane.file, "DoNotDisturb", "WhenFullscreen", value)
                }
            }
        }
    }

    Group {
        title: "Notification Banners"

        Setting {
            title: "Show banners"
            Picker {
                choices: [
                    { name: "Top Right", value: 3 },
                    { name: "Top Centre", value: 2 },
                    { name: "Top Left", value: 1 },
                    { name: "Bottom Right", value: 6 },
                    { name: "Bottom Centre", value: 5 },
                    { name: "Bottom Left", value: 4 },
                ]
                value: prefs.revision >= 0 ? prefs.read(pane.file, "Notifications", "PopupPosition", 3) : 3
                onChosen: value => prefs.write(pane.file, "Notifications", "PopupPosition", value)
            }
        }
        Setting {
            title: "Keep banners on screen for"
            Picker {
                choices: [
                    { name: "3 seconds", value: 3000 },
                    { name: "5 seconds", value: 5000 },
                    { name: "10 seconds", value: 10000 },
                    { name: "Until dismissed", value: 0 },
                ]
                value: prefs.revision >= 0 ? prefs.read(pane.file, "Notifications", "PopupTimeout", 5000) : 5000
                onChosen: value => prefs.write(pane.file, "Notifications", "PopupTimeout", value)
            }
        }
        Setting {
            title: "Show badges on Dock icons"
            Switch {
                controlSize: Look.switchSize
                checked: prefs.revision >= 0 && prefs.read(pane.file, "Badges", "InTaskManager", true) === true
                onToggled: prefs.write(pane.file, "Badges", "InTaskManager", checked)
            }
        }
    }

    // Each app that has notified, with its icon and what its notifications do, as WaveOS
    // lists them; a click opens what can be set for it.
    Group {
        title: "Application Notifications"
        visible: pane.apps.length > 0

        Repeater {
            model: pane.apps

            Setting {
                id: app
                required property string modelData
                readonly property var info: applications.info(modelData)
                readonly property string group: "Applications/" + modelData
                readonly property bool banners: prefs.revision >= 0 && prefs.read(pane.file, group, "ShowPopups", true) === true
                readonly property bool listed: prefs.revision >= 0 && prefs.read(pane.file, group, "ShowInHistory", true) === true
                readonly property bool sounds: prefs.revision >= 0 && prefs.read(pane.file, group, "PlaySound", true) === true
                readonly property bool persistent: prefs.revision >= 0 && prefs.read(pane.file, group, "Persistent", false) === true
                title: info.name
                subtitle: !banners && !listed ? "Off"
                    : [banners ? (persistent ? "Alerts" : "Banners") : "", sounds ? "Sounds" : "", listed && !banners ? "Notification Center" : ""].filter(s => s).join(", ")
                appIcon: info.icon ? "image://icon/" + info.icon : ""
                opens: true
                onActivated: {
                    appSheet.app = app.modelData;
                    appSheet.open();
                }
            }
        }
    }
    Note {
        visible: pane.apps.length === 0
        text: "Apps appear here once they have sent a notification."
    }

    // What one app's notifications do, as WaveOS's page for an app has it.
    Sheet {
        id: appSheet

        property string app: ""
        readonly property var info: app ? applications.info(app) : ({})
        readonly property string group: "Applications/" + app
        readonly property bool banners: prefs.revision >= 0 && app !== "" && prefs.read(pane.file, group, "ShowPopups", true) === true
        readonly property bool listed: prefs.revision >= 0 && app !== "" && prefs.read(pane.file, group, "ShowInHistory", true) === true
        readonly property bool persistent: prefs.revision >= 0 && app !== "" && prefs.read(pane.file, group, "Persistent", false) === true
        readonly property bool allowed: banners || listed

        parent: T.Overlay.overlay
        width: Look.chooserWidth

        contentItem: Column {
            spacing: Tokens.sheetLooks.spacing / 2

            Text {
                text: appSheet.info.name ?? ""
                color: Tokens.colors.labelsPrimary
                font: Tokens.headlineRegular
            }
            Group {
                Setting {
                    title: "Allow notifications"
                    Switch {
                        controlSize: Look.switchSize
                        checked: appSheet.allowed
                        onToggled: {
                            prefs.write(pane.file, appSheet.group, "ShowPopups", checked);
                            prefs.write(pane.file, appSheet.group, "ShowInHistory", checked);
                        }
                    }
                }
                Setting {
                    enabled: appSheet.allowed
                    title: "Alert style"
                    Picker {
                        choices: [
                            { name: "None", value: "none" },
                            { name: "Temporary", value: "temporary" },
                            { name: "Persistent", value: "persistent" },
                        ]
                        value: !appSheet.banners ? "none" : appSheet.persistent ? "persistent" : "temporary"
                        onChosen: value => {
                            prefs.write(pane.file, appSheet.group, "ShowPopups", value !== "none");
                            prefs.write(pane.file, appSheet.group, "Persistent", value === "persistent");
                        }
                    }
                }
                Setting {
                    enabled: appSheet.allowed
                    title: "Show in Notification Center"
                    Switch {
                        controlSize: Look.switchSize
                        checked: appSheet.listed
                        onToggled: prefs.write(pane.file, appSheet.group, "ShowInHistory", checked)
                    }
                }
                Setting {
                    enabled: appSheet.allowed
                    title: "Play sound for notification"
                    Switch {
                        controlSize: Look.switchSize
                        checked: prefs.revision >= 0 && appSheet.app !== "" && prefs.read(pane.file, appSheet.group, "PlaySound", true) === true
                        onToggled: prefs.write(pane.file, appSheet.group, "PlaySound", checked)
                    }
                }
            }
            Note {
                text: "Temporary banners go away on their own; persistent ones stay until you deal with them."
            }
            PushButton {
                anchors.right: parent.right
                style: PushButton.Preferred
                text: "Done"
                onClicked: appSheet.close()
            }
        }
    }
}
