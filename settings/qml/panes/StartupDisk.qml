import QtQuick
import WaveOS.Design
import WaveOSSettings

// General's Startup Disk, as WaveOS has it: the systems this computer can start up from,
// the one it starts now ticked; choosing another makes it the one it starts from (which asks
// for an administrator), and Restart... restarts into the one chosen. They are GRUB's,
// through the waveos-startup-disk helpers.
Pane {
    id: pane
    title: "Startup Disk"

    property string chosen: ""
    readonly property string current: (machine.startupDisks.find(disk => disk.isDefault) || {}).name || ""

    Component.onCompleted: machine.readStartupDisks()

    Note {
        text: "Select the system you want to use to start up your computer."
    }
    Group {
        Setting {
            visible: machine.startupDisks.length === 0
            title: "No systems were found."
        }
        Repeater {
            model: machine.startupDisks
            Setting {
                required property var modelData
                title: modelData.name
                iconSource: "qrc:/symbols/pane-storage.svg"
                iconColorName: "graysGray"
                value: modelData.isDefault ? "✓" : ""
                opens: !modelData.isDefault
                onActivated: if (!modelData.isDefault) machine.setStartupDisk(modelData.name)
            }
        }
    }
    Note {
        visible: machine.trouble !== ""
        text: machine.trouble
    }

    Footer {
        help: "The computer starts up from the system ticked. Choose another to start up from it from now on; Restart... restarts into it now. Changing it asks for an administrator's password."

        PushButton {
            enabled: pane.current !== ""
            text: "Restart…"
            onClicked: machine.restartInto(pane.current)
        }
    }
}
