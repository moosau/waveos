pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design
import WaveOSTextEdit

// Edit > Spelling and Grammar > Show Spelling and Grammar, WaveOS's spelling panel: the
// misspelt word found in the document, in a field to correct it in, with Change and Find
// Next beside it; the guesses for it, with Ignore, Learn (Unlearn for a word learned) and
// Guess beside them; and the language the words are checked in. Find Next selects the next
// misspelt word in the document after the selection, going round the end. (Check grammar
// and Define are not here: WaveOS has no grammar checker or dictionary to ask.)
PanelWindow {
    id: panel

    required property var host
    readonly property SpellChecker spelling: host.spelling
    // The misspelt word found, {start, end, word}, or an empty map.
    property var current: ({})
    property var guesses: []
    readonly property bool found: current.word !== undefined

    panelTitle: "Spelling and Grammar"
    width: Look.spellingPanelWidth
    height: Look.spellingPanelHeight
    minimumWidth: width
    maximumWidth: width
    minimumHeight: height
    maximumHeight: height

    function findNext() {
        const next = host.findMisspelling();
        current = next;
        field.text = next.word !== undefined ? next.word : "";
        guesses = next.word !== undefined ? spelling.suggestions(next.word) : [];
        guessList.currentIndex = -1;
    }
    function change() {
        if (!found || field.text === "")
            return;
        host.useGuess(current, field.text);
        findNext();
    }

    readonly property real margin: Look.spellingPanelMargin
    readonly property real buttonWidth: Look.spellingButtonWidth
    readonly property real leftWidth: width - 3 * margin - buttonWidth

    TextField {
        id: field

        x: panel.margin
        y: panel.margin
        width: panel.leftWidth
        placeholderText: panel.found ? "" : "No misspelt words found"
        onAccepted: panel.change()
    }
    Column {
        x: panel.width - panel.margin - panel.buttonWidth
        y: panel.margin
        spacing: Look.spellingButtonSpacing

        PushButton {
            width: panel.buttonWidth
            text: "Change"
            enabled: panel.found && field.text !== ""
            onClicked: panel.change()
        }
        PushButton {
            width: panel.buttonWidth
            text: "Find Next"
            onClicked: panel.findNext()
        }
    }

    // The guesses: a white list in a hairline frame.
    Rectangle {
        id: listFrame

        x: panel.margin
        y: panel.margin + Look.spellingListTop
        width: panel.leftWidth
        height: Look.spellingListHeight
        color: Tokens.colors.textBackground
        border.width: 1
        border.color: Tokens.colors.labelsQuaternary
        clip: true

        ListView {
            id: guessList

            anchors.fill: parent
            anchors.margins: 1
            model: panel.guesses
            currentIndex: -1
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {}
            delegate: ListItem {
                required property string modelData
                required property int index

                width: ListView.view.width
                text: modelData
                highlighted: ListView.isCurrentItem
                onClicked: {
                    guessList.currentIndex = index;
                    field.text = modelData;
                }
                onDoubleClicked: {
                    field.text = modelData;
                    panel.change();
                }
            }
        }
    }
    Column {
        x: panel.width - panel.margin - panel.buttonWidth
        y: listFrame.y
        spacing: Look.spellingButtonSpacing

        PushButton {
            width: panel.buttonWidth
            text: "Ignore"
            enabled: panel.found
            onClicked: {
                panel.spelling.ignore(panel.current.word);
                panel.findNext();
            }
        }
        PushButton {
            readonly property bool learned: field.text !== "" && (panel.spelling.language, panel.guesses, panel.spelling.isLearned(field.text))

            width: panel.buttonWidth
            text: learned ? "Unlearn" : "Learn"
            enabled: field.text !== ""
            onClicked: {
                if (learned) {
                    panel.spelling.unlearn(field.text);
                } else {
                    panel.spelling.learn(field.text);
                    panel.findNext();
                }
            }
        }
        PushButton {
            width: panel.buttonWidth
            text: "Guess"
            enabled: field.text !== ""
            onClicked: {
                panel.guesses = panel.spelling.suggestions(field.text);
                guessList.currentIndex = -1;
            }
        }
    }

    // The language the words are checked in.
    PopUpButton {
        id: languagePopUp

        x: panel.margin
        y: listFrame.y + listFrame.height + Look.spellingPanelMargin
        width: panel.leftWidth
        model: [displayText]
        displayText: {
            if (panel.spelling.language === "")
                return panel.spelling.automaticName;
            const all = panel.spelling.languages;
            for (let i = 0; i < all.length; ++i) {
                if (all[i].tag === panel.spelling.language)
                    return all[i].name;
            }
            return panel.spelling.language;
        }
        menu: Menu {
            id: languageMenu

            MenuItem {
                text: panel.spelling.automaticName
                checkable: true
                checked: panel.spelling.language === ""
                onTriggered: panel.spelling.language = ""
            }
            MenuSeparator {}
            Instantiator {
                model: panel.spelling.languages
                delegate: MenuItem {
                    required property var modelData
                    text: modelData.name
                    checkable: true
                    checked: panel.spelling.language === modelData.tag
                    onTriggered: panel.spelling.language = modelData.tag
                }
                onObjectAdded: (index, object) => languageMenu.insertItem(index + 2, object)
                onObjectRemoved: (index, object) => languageMenu.removeItem(object)
            }
        }
    }
}
