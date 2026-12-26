import QtQuick
import WaveOS.Design
import WaveOSSettings

// Default Apps: which app opens each kind of thing — links, email, folders, documents,
// pictures, music, videos — and which terminal opens.
Pane {
    id: pane
    title: "Default Apps"

    Group {
        Repeater {
            model: applications.defaults

            Setting {
                id: kind
                required property var modelData
                title: modelData.title

                Picker {
                    enabled: kind.modelData.choices.length > 0
                    choices: kind.modelData.choices.length > 0
                        ? kind.modelData.choices.map(choice => ({ name: choice.name, value: choice.id }))
                        : [{ name: "No app installed", value: "" }]
                    value: kind.modelData.choices.length > 0 ? kind.modelData.current : ""
                    onChosen: value => applications.setDefault(kind.modelData.kind, value)
                }
            }
        }
    }
    Note {
        text: "A file can still be opened with any other app from its menu in Files."
    }
}
