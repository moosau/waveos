import QtQuick
import WaveOS.Design
import WaveOSSettings

// Login Items: the apps that open by themselves when you log in.
Pane {
    id: pane
    title: "Login Items & Extensions"

    Group {
        title: "Open at Login"

        Repeater {
            model: applications.loginItems

            Setting {
                id: item
                required property var modelData
                title: modelData.name

                Row {
                    spacing: 8
                    Switch {
                        controlSize: Look.switchSize
                        anchors.verticalCenter: parent.verticalCenter
                        checked: item.modelData.enabled
                        onToggled: applications.setLoginItemEnabled(item.modelData.file, checked)
                    }
                    PushButton {
                        text: "Remove"
                        onClicked: applications.removeLoginItem(item.modelData.file)
                    }
                }
            }
        }
        Setting {
            visible: applications.loginItems.length === 0
            title: "No apps open at login."
        }
        Setting {
            title: ""
            PushButton {
                text: "Add App…"
                onClicked: appChooser.open()
            }
        }
    }
    Note {
        text: "These apps open each time you log in. Switch one off to keep it in the list without opening it."
    }

    Chooser {
        id: appChooser
        title: "Open at Login"
        hint: "Search apps"
        items: applications.all.map(app => ({ name: app.name, icon: app.icon, value: app.id }))
        onChosen: value => applications.addLoginItem(value)
    }
}
