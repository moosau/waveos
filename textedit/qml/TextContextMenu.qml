pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design
import WaveOSTextEdit

// What a right click on the text shows, as TextEdit's: on a misspelt word, the guesses for
// it first ("No Guesses Found" when there are none), then Ignore Spelling and Learn
// Spelling; then Cut, Copy and Paste; then the Spelling and Grammar and Substitutions
// submenus, as in the Edit menu.
TextMenu {
    id: menu

    required property var host
    // The misspelt word clicked on, {start, end, word}, or an empty map.
    property var misspelling: ({})
    property var guesses: []
    readonly property bool misspelt: menu.misspelling.word !== undefined

    Instantiator {
        model: menu.guesses
        delegate: TextMenuItem {
            required property string modelData
            text: modelData
            onTriggered: menu.host.useGuess(menu.misspelling, modelData)
        }
        onObjectAdded: (index, object) => menu.insertItem(index, object)
        onObjectRemoved: (index, object) => menu.removeItem(object)
    }
    TextMenuItem {
        text: "No Guesses Found"
        enabled: false
        shown: menu.misspelt && menu.guesses.length === 0
    }
    MenuSeparator {
        visible: menu.misspelt
        height: visible ? implicitHeight : 0
    }
    TextMenuItem {
        text: "Ignore Spelling"
        shown: menu.misspelt
        onTriggered: menu.host.spelling.ignore(menu.misspelling.word)
    }
    TextMenuItem {
        text: "Learn Spelling"
        shown: menu.misspelt
        onTriggered: menu.host.spelling.learn(menu.misspelling.word)
    }
    MenuSeparator {
        visible: menu.misspelt
        height: visible ? implicitHeight : 0
    }
    TextMenuItem {
        text: "Cut"
        enabled: menu.host.hasSelection
        onTriggered: menu.host.cut()
    }
    TextMenuItem {
        text: "Copy"
        enabled: menu.host.hasSelection
        onTriggered: menu.host.copy()
    }
    TextMenuItem {
        text: "Paste"
        onTriggered: menu.host.paste()
    }
    MenuSeparator {}
    TextMenu {
        title: "Spelling and Grammar"

        TextMenuItem { text: "Show Spelling and Grammar"; onTriggered: menu.host.showSpellingPanel() }
        TextMenuItem { text: "Check Document Now"; onTriggered: menu.host.checkDocumentNow() }
        MenuSeparator {}
        SettingItem { text: "Check Spelling While Typing"; key: "checkSpellingWhileTyping" }
    }
    TextMenu {
        title: "Substitutions"

        SettingItem { text: "Smart Quotes"; key: "smartQuotes" }
        SettingItem { text: "Smart Dashes"; key: "smartDashes" }
        SettingItem { text: "Smart Links"; key: "smartLinks" }
        SettingItem { text: "Text Replacement"; key: "textReplacement" }
    }

    // A row ticked while one of TextEdit's settings is on, which turns it on and off. (The
    // row ticks itself when chosen, which would leave it no longer following the setting.)
    component SettingItem: TextMenuItem {
        required property string key
        checkable: true
        checked: textEdit[key]
        onTriggered: {
            textEdit[key] = !textEdit[key];
            checked = Qt.binding(() => textEdit[key]);
        }
    }
}
