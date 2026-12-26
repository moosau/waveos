import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSSettings

// General's Transfer or Reset, as WaveOS has it, for what WaveOS can reset: this account's
// settings, put back to WaveOS's own (Machine::resetSettings keeps the old ones in a dated
// folder and logs out). Documents and everything else in the home folder stay.
// Migration Assistant and erasing the whole computer are left out.
Pane {
    id: pane
    title: "Transfer or Reset"

    Group {
        Setting {
            title: "Reset All Settings"
            subtitle: "Puts this account's settings back as WaveOS has them, and logs out. Your documents and files are kept."
            PushButton {
                text: "Reset All Settings…"
                onClicked: confirm.open()
            }
        }
    }

    Footer {
        help: "Resetting puts the look, the Dock, the menu bar, shortcuts and every other setting of this account back as they came, the next time you log in. The old settings are kept in a folder in ~/.config, named waveos-reset and the date."
    }

    Alert {
        id: confirm
        parent: T.Overlay.overlay
        title: "Reset all settings?"
        message: "This account's settings go back as they came, and you are logged out now. Save your work first."
        buttons: ["Cancel", "Reset"]
        defaultButton: 0
        destructiveButton: 1
        onButtonClicked: index => {
            if (index === 1)
                machine.resetSettings();
        }
    }
}
