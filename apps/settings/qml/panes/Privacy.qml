import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSSettings

// Privacy & Security, as WaveOS lays it out:
// what the pane is for in a box at the top; Location Services in a box of its own; then
// each kind of thing apps ask for, with its symbol and how many apps have been allowed,
// opening the apps that asked, each with a switch. They are the desktop portal's answers
// (the privacy object); an app is listed once it has asked. Under Security, whether the
// disk is encrypted. Kinds with nothing behind them here (Contacts, Calendars,
// Photos, Full Disk Access, and services WaveOS does not have) are left out.
Pane {
    id: pane
    title: "Privacy & Security"

    Component.onCompleted: privacy.refresh()

    // Each kind's symbol and tile colour, as WaveOS's.
    readonly property var looks: ({
        "location": { icon: "qrc:/symbols/location.svg", colour: "accentsBlue" },
        "camera": { icon: "qrc:/symbols/privacy-camera.svg", colour: "accentsGreen" },
        "screen": { icon: "qrc:/symbols/privacy-screen.svg", colour: "accentsRed" },
        "background": { icon: "qrc:/symbols/privacy-background.svg", colour: "graysGray" }
    })
    function kind(key) {
        return privacy.kinds.find(k => k.key === key) || { apps: [] };
    }
    function allowedCount(entry) {
        return entry.apps.filter(app => app.allowed).length;
    }

    Group {
        PaneHeader {
            title: "Privacy"
            description: "Control which apps can use your location and camera and record your screen, and which can keep working in the background."
            iconSource: "qrc:/symbols/pane-privacy.svg"
        }
    }

    Group {
        Setting {
            readonly property var entry: pane.kind("location")
            title: "Location Services"
            iconSource: pane.looks.location.icon
            iconColorName: pane.looks.location.colour
            value: !privacy.locationOn ? "Off" : String(pane.allowedCount(entry))
            opens: true
            onActivated: {
                kindSheet.key = "location";
                kindSheet.open();
            }
        }
    }

    Group {
        Repeater {
            model: privacy.kinds.filter(k => k.key !== "location")
            Setting {
                required property var modelData
                title: modelData.title
                subtitle: pane.allowedCount(modelData) === 0 ? "None"
                    : pane.allowedCount(modelData) === 1 ? "1 app" : pane.allowedCount(modelData) + " apps"
                iconSource: (pane.looks[modelData.key] || {}).icon || ""
                iconColorName: (pane.looks[modelData.key] || {}).colour || "graysGray"
                opens: true
                onActivated: {
                    kindSheet.key = modelData.key;
                    kindSheet.open();
                }
            }
        }
    }

    Group {
        title: "Security"
        Setting {
            title: "Disk Encryption"
            subtitle: privacy.diskEncrypted
                ? "The disk the system is on is encrypted, so its data can't be read without your password."
                : "The disk the system is on is not encrypted. It can only be encrypted when WaveOS is installed."
            value: privacy.diskEncrypted ? "On" : "Off"
        }
    }

    Footer {
        help: "Apps that run in their own sandbox ask before they use your location or camera, record your screen or keep working in the background. Each kind lists the apps that have asked; turn one off to take its permission back."
    }

    // One kind's apps, each with a switch; Location Services also has its own switch.
    Sheet {
        id: kindSheet

        property string key: "location"
        readonly property var entry: pane.kind(key)

        parent: T.Overlay.overlay
        width: Look.chooserWidth

        contentItem: Column {
            spacing: Tokens.sheetLooks.spacing / 2

            Text {
                text: kindSheet.entry.title || ""
                color: Tokens.colors.labelsPrimary
                font: Tokens.headlineRegular
            }
            Group {
                visible: kindSheet.key === "location"
                Setting {
                    title: "Location Services"
                    Switch {
                        controlSize: Look.switchSize
                        checked: privacy.locationOn
                        onToggled: privacy.setLocationOn(checked)
                    }
                }
            }
            Group {
                Setting {
                    visible: kindSheet.entry.apps.length === 0
                    title: "No apps have asked."
                }
                Repeater {
                    model: kindSheet.entry.apps
                    Setting {
                        id: appRow
                        required property var modelData
                        title: modelData.name
                        appIcon: "image://icon/" + modelData.icon
                        enabled: kindSheet.key !== "location" || privacy.locationOn
                        Switch {
                            controlSize: Look.switchSize
                            checked: appRow.modelData.allowed
                            onToggled: privacy.setAllowed(kindSheet.key, appRow.modelData.app, checked)
                        }
                    }
                }
            }
            PushButton {
                anchors.right: parent.right
                style: PushButton.Preferred
                text: "Done"
                onClicked: kindSheet.close()
            }
        }
    }
}
