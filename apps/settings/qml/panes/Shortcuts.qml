import QtQuick
import WaveOS.Design
import WaveOSSettings

// Keyboard Shortcuts: every shortcut that works everywhere, by program, searchable. A
// shortcut is changed by clicking it and pressing the new keys, as on WaveOS; Delete
// clears it and Escape leaves it as it was.
Pane {
    id: pane
    title: "Keyboard Shortcuts"

    property string recording: ""
    property string filter: ""
    property string clash: ""

    readonly property var shown: {
        const words = filter.trim().toLowerCase();
        return shortcuts.actions.filter(entry => words.length === 0
            || entry.actionName.toLowerCase().indexOf(words) >= 0
            || entry.componentName.toLowerCase().indexOf(words) >= 0
            || entry.keys.join(" ").toLowerCase().indexOf(words) >= 0);
    }
    readonly property var programs: {
        const names = [];
        for (const entry of shown) {
            if (names.indexOf(entry.componentName) < 0)
                names.push(entry.componentName);
        }
        return names;
    }

    function idOf(entry) {
        return entry.component + "/" + entry.action;
    }

    SearchField {
        id: shortcutsSearch
        width: parent.width
        placeholderText: "Search shortcuts"
        onTextChanged: pane.filter = text
        // As macOS: Escape empties the field first, then leaves it.
        Keys.onEscapePressed: if (!shortcutsSearch.clearFirst()) shortcutsSearch.focus = false
    }

    Note {
        visible: pane.clash.length > 0
        color: Tokens.colors.accentsRed
        text: pane.clash
    }

    Repeater {
        model: pane.programs

        Group {
            id: program
            required property string modelData
            title: modelData

            Repeater {
                model: pane.shown.filter(entry => entry.componentName === program.modelData)

                Setting {
                    id: row
                    required property var modelData
                    readonly property bool listening: pane.recording === pane.idOf(modelData)
                    title: modelData.actionName

                    PushButton {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: row.modelData.custom && !row.listening
                        style: PushButton.Borderless
                        controlSize: Design.Small
                        text: "Restore"
                        onClicked: shortcuts.restore(row.modelData.component, row.modelData.action)
                    }

                    // The keys of the shortcut, in the kit's text field: pressed, it takes
                    // the next keys typed (with its focus ring while it waits for them).
                    TextField {
                        id: keys
                        width: Look.shortcutWidth
                        readOnly: true
                        selectByMouse: false
                        horizontalAlignment: TextInput.AlignHCenter
                        text: row.listening ? "" : row.modelData.keys.join("  ")
                        placeholderText: row.listening ? "Type shortcut" : "None"

                        function finish() {
                            pane.recording = "";
                            keys.focus = false;
                        }

                        Keys.onPressed: event => {
                            if (!row.listening)
                                return;
                            event.accepted = true;
                            if (event.key === Qt.Key_Escape && event.modifiers === Qt.NoModifier) {
                                keys.finish();
                                return;
                            }
                            if ((event.key === Qt.Key_Backspace || event.key === Qt.Key_Delete) && event.modifiers === Qt.NoModifier) {
                                shortcuts.assign(row.modelData.component, row.modelData.action, 0);
                                keys.finish();
                                return;
                            }
                            const code = shortcuts.code(event.key, event.modifiers);
                            if (code === 0)
                                return;
                            const holder = shortcuts.holder(code);
                            const mine = row.modelData.componentName + ": " + row.modelData.actionName;
                            if (holder.length > 0 && holder !== mine) {
                                pane.clash = shortcuts.text(code) + " is already used by " + holder + ". Choose another, or change that one first.";
                                return;
                            }
                            shortcuts.assign(row.modelData.component, row.modelData.action, code);
                            keys.finish();
                        }
                        onActiveFocusChanged: {
                            if (activeFocus) {
                                pane.clash = "";
                                pane.recording = pane.idOf(row.modelData);
                            } else if (row.listening) {
                                pane.recording = "";
                            }
                        }
                    }
                }
            }
        }
    }

    Note {
        visible: pane.shown.length === 0
        text: shortcuts.actions.length === 0 ? "The shortcut service is not answering." : "No shortcut matches “" + pane.filter + "”."
    }
}