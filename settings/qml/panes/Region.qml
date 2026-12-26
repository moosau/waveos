import QtQuick
import WaveOS.Design
import WaveOSSettings

// Language & Region: the language the system speaks, and the region whose way of writing
// dates, times, numbers and money it uses. Both are read at login, from plasma-localerc.
Pane {
    id: pane
    title: "Language & Region"

    readonly property string file: "plasma-localerc"
    readonly property var choices: region.locales.map(locale => ({ name: locale.label, value: locale.name }))
    readonly property string formats: prefs.revision >= 0 ? prefs.read(file, "Formats", "LANG", "en_US.UTF-8") : ""
    // LANGUAGE is a list, "en_GB:en_US"; the first is the one used.
    readonly property string language: {
        const list = prefs.revision >= 0 ? prefs.read(file, "Translations", "LANGUAGE", "") : "";
        const first = String(list).split(":")[0];
        return first.length > 0 ? first + ".UTF-8" : formats;
    }
    readonly property var sample: region.sample(formats)
    property bool changedHere: false

    Group {
        Setting {
            title: "Preferred language"
            Picker {
                choices: pane.choices
                value: pane.language
                onChosen: value => {
                    prefs.write(pane.file, "Translations", "LANGUAGE", String(value).split(".")[0]);
                    pane.changedHere = true;
                }
            }
        }
        Setting {
            title: "Region"
            subtitle: "Sets how dates, times, numbers and money are written"
            Picker {
                choices: pane.choices
                value: pane.formats
                onChosen: value => {
                    prefs.write(pane.file, "Formats", "LANG", value);
                    pane.changedHere = true;
                }
            }
        }
    }
    Note {
        visible: pane.changedHere
        color: Tokens.colors.accentLabel
        text: "Log out and back in for every app to use the new language and region."
    }
    Note {
        text: "Only languages that are installed are listed. Other languages come with their language support."
    }

    Group {
        title: "Formats in This Region"

        Setting {
            title: "Date"
            value: pane.sample.date
        }
        Setting {
            title: "Time"
            value: pane.sample.time
        }
        Setting {
            title: "Number"
            value: pane.sample.number
        }
        Setting {
            title: "Currency"
            value: pane.sample.currency
        }
    }
}
