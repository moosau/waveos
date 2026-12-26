import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSSettings

// Sharing, as WaveOS has it: the services that let other computers in, each with a
// switch, then the computer's local hostname with Edit.... Remote Login is the ssh service,
// when it is installed; the name is hostnamed's, the one typed kept as it is and the
// network's made of it. Turning a service on or changing the name asks for an
// administrator's password through polkit. File, screen and media sharing have
// nothing behind them here and are left out.
Pane {
    id: pane
    title: "Sharing"

    Component.onCompleted: machine.readSharing()

    Group {
        title: "Advanced"
        visible: machine.remoteLoginInstalled

        Setting {
            title: "Remote Login"
            subtitle: machine.remoteLogin ? "Others can log in to this computer over ssh." : ""
            iconSource: "qrc:/symbols/actions.svg"
            iconColorName: "graysGray"
            Switch {
                controlSize: Look.switchSize
                checked: machine.remoteLogin
                onToggled: machine.setRemoteLogin(checked)
            }
        }
    }
    Note {
        visible: !machine.remoteLoginInstalled
        text: "No sharing services are installed on this computer."
    }

    Group {
        Setting {
            title: "Local hostname"
            subtitle: "Computers on your local network can reach yours at this address."
            Row {
                spacing: Tokens.formLooks.trailingSpacing
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: machine.hostName.replace(/[^A-Za-z0-9]+/g, "-").replace(/^-|-$/g, "") + ".local"
                    color: Tokens.colors.labelsSecondary
                    font: Tokens.bodyRegular
                }
                PushButton {
                    text: "Edit…"
                    onClicked: {
                        nameField.text = machine.hostName;
                        nameSheet.open();
                    }
                }
            }
        }
    }
    Note {
        visible: machine.trouble !== ""
        text: machine.trouble
    }

    Footer {
        help: "Remote Login lets someone on another computer log in to this one with ssh, using an account's name and password. The local hostname is the computer's name on your network."
    }

    // Edit...: the computer's name.
    Sheet {
        id: nameSheet

        parent: T.Overlay.overlay
        width: Look.chooserWidth

        contentItem: Column {
            spacing: Tokens.sheetLooks.spacing / 2

            Group {
                Setting {
                    title: "Computer name"
                    TextField {
                        id: nameField
                        width: Look.fieldWidth
                    }
                }
            }
            Row {
                anchors.right: parent.right
                spacing: Tokens.formLooks.trailingSpacing
                PushButton {
                    text: "Cancel"
                    onClicked: nameSheet.close()
                }
                PushButton {
                    style: PushButton.Preferred
                    text: "OK"
                    enabled: nameField.text.trim().length > 0
                    onClicked: {
                        machine.setHostName(nameField.text);
                        nameSheet.close();
                    }
                }
            }
        }
    }
}
