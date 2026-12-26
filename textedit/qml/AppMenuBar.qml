import QtQuick
import Qt.labs.platform as Platform
import WaveOS.Design
import WaveOSTextEdit

// TextEdit's menus, for the menu bar along the top of the screen: the app's own menu bar,
// which the desktop's platform theme publishes on the session bus, where WaveOS's shell
// reads it (as Files's, files/qml/AppMenuBar.qml). File, Edit, Format, View, Window and Help,
// as TextEdit has them, ⌘ being Ctrl. The text view takes the editing keys (⌘Z, ⌘C...)
// itself while it has the focus; these work for the rest.
Platform.MenuBar {
    id: bar

    required property var host
    required property DocumentHandler handler

    readonly property bool rich: handler.richText

    Platform.Menu {
        title: "File"

        Platform.MenuItem { text: "New"; shortcut: "Ctrl+N"; onTriggered: textEdit.openDocument("") }
        Platform.MenuItem { text: "Open…"; shortcut: "Ctrl+O"; onTriggered: bar.host.showOpenDialog() }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Close"; shortcut: "Ctrl+W"; onTriggered: bar.host.close() }
        Platform.MenuItem { text: "Save…"; shortcut: "Ctrl+S"; onTriggered: bar.host.saveDocument() }
        Platform.MenuItem { text: "Save As…"; shortcut: "Ctrl+Shift+S"; onTriggered: bar.host.showSaveDialog() }
        Platform.MenuItem { text: "Export as PDF…"; onTriggered: bar.host.showExportDialog() }
        Platform.MenuItem {
            text: "Revert to Saved"
            enabled: bar.handler.modified && bar.handler.fileUrl.toString() !== ""
            onTriggered: bar.host.revertDocument()
        }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Page Setup…"; shortcut: "Ctrl+Shift+P"; onTriggered: bar.handler.pageSetup() }
        Platform.MenuItem { text: "Print…"; shortcut: "Ctrl+P"; onTriggered: bar.handler.print() }
    }

    Platform.Menu {
        title: "Edit"

        Platform.MenuItem { text: "Undo"; shortcut: "Ctrl+Z"; enabled: bar.host.canUndo; onTriggered: bar.host.undo() }
        Platform.MenuItem { text: "Redo"; shortcut: "Ctrl+Shift+Z"; enabled: bar.host.canRedo; onTriggered: bar.host.redo() }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Cut"; shortcut: "Ctrl+X"; enabled: bar.host.hasSelection; onTriggered: bar.host.cut() }
        Platform.MenuItem { text: "Copy"; shortcut: "Ctrl+C"; enabled: bar.host.hasSelection; onTriggered: bar.host.copy() }
        Platform.MenuItem { text: "Paste"; shortcut: "Ctrl+V"; onTriggered: bar.host.paste() }
        Platform.MenuItem { text: "Paste and Match Style"; shortcut: "Ctrl+Alt+Shift+V"; onTriggered: bar.host.pasteAndMatchStyle() }
        Platform.MenuItem { text: "Delete"; enabled: bar.host.hasSelection; onTriggered: bar.host.deleteSelection() }
        Platform.MenuItem { text: "Select All"; shortcut: "Ctrl+A"; onTriggered: bar.host.selectAll() }
        Platform.MenuSeparator {}
        Platform.Menu {
            title: "Find"
            Platform.MenuItem { text: "Find…"; shortcut: "Ctrl+F"; onTriggered: bar.host.showFind() }
            Platform.MenuItem { text: "Find Next"; shortcut: "Ctrl+G"; onTriggered: bar.host.findNext() }
            Platform.MenuItem { text: "Find Previous"; shortcut: "Ctrl+Shift+G"; onTriggered: bar.host.findPrevious() }
            Platform.MenuItem { text: "Use Selection for Find"; shortcut: "Ctrl+E"; enabled: bar.host.hasSelection; onTriggered: bar.host.useSelectionForFind() }
        }
        // Spelling, as TextEdit's (Check Grammar With Spelling is not here: there is no
        // grammar checker on WaveOS to ask).
        Platform.Menu {
            title: "Spelling and Grammar"
            Platform.MenuItem { text: "Show Spelling and Grammar"; shortcut: "Ctrl+:"; onTriggered: bar.host.showSpellingPanel() }
            Platform.MenuItem { text: "Check Document Now"; shortcut: "Ctrl+;"; onTriggered: bar.host.checkDocumentNow() }
            Platform.MenuSeparator {}
            SettingItem { text: "Check Spelling While Typing"; key: "checkSpellingWhileTyping" }
        }
        // What typing changes as it goes (DocumentHandler.typeCharacter).
        Platform.Menu {
            title: "Substitutions"
            SettingItem { text: "Smart Quotes"; key: "smartQuotes" }
            SettingItem { text: "Smart Dashes"; key: "smartDashes" }
            SettingItem { text: "Smart Links"; key: "smartLinks" }
            SettingItem { text: "Text Replacement"; key: "textReplacement" }
        }
    }

    // An entry ticked while one of TextEdit's settings is on, which turns it on and off.
    component SettingItem: Platform.MenuItem {
        required property string key
        checkable: true
        checked: textEdit[key]
        onTriggered: {
            textEdit[key] = !textEdit[key];
            checked = Qt.binding(() => textEdit[key]);
        }
    }

    Platform.Menu {
        title: "Format"

        Platform.Menu {
            title: "Font"
            enabled: bar.rich
            Platform.MenuItem { text: "Show Fonts"; shortcut: "Ctrl+T"; onTriggered: bar.host.showFonts() }
            Platform.MenuItem { text: "Bold"; shortcut: "Ctrl+B"; checkable: true; checked: bar.handler.bold; onTriggered: bar.handler.setBold(!bar.handler.bold) }
            Platform.MenuItem { text: "Italic"; shortcut: "Ctrl+I"; checkable: true; checked: bar.handler.italic; onTriggered: bar.handler.setItalic(!bar.handler.italic) }
            Platform.MenuItem { text: "Underline"; shortcut: "Ctrl+U"; checkable: true; checked: bar.handler.underline; onTriggered: bar.handler.setUnderline(!bar.handler.underline) }
            Platform.MenuItem { text: "Strikethrough"; checkable: true; checked: bar.handler.strikeOut; onTriggered: bar.handler.setStrikeOut(!bar.handler.strikeOut) }
            Platform.MenuSeparator {}
            Platform.MenuItem { text: "Bigger"; shortcut: "Ctrl+="; onTriggered: bar.handler.changeFontSize(1) }
            Platform.MenuItem { text: "Smaller"; shortcut: "Ctrl+-"; onTriggered: bar.handler.changeFontSize(-1) }
            Platform.MenuSeparator {}
            Platform.MenuItem { text: "Show Colors"; shortcut: "Ctrl+Shift+C"; onTriggered: bar.host.showColors() }
        }
        Platform.Menu {
            title: "Text"
            enabled: bar.rich
            // Chosen again, an entry that is ticked lost its tick: each sets it anew once it is chosen.
            Platform.MenuItem { text: "Align Left"; shortcut: "Ctrl+{"; checkable: true; checked: bar.handler.alignment === 0; onTriggered: { bar.handler.setAlignment(0); checked = Qt.binding(() => bar.handler.alignment === 0); } }
            Platform.MenuItem { text: "Center"; shortcut: "Ctrl+|"; checkable: true; checked: bar.handler.alignment === 1; onTriggered: { bar.handler.setAlignment(1); checked = Qt.binding(() => bar.handler.alignment === 1); } }
            Platform.MenuItem { text: "Justify"; checkable: true; checked: bar.handler.alignment === 3; onTriggered: { bar.handler.setAlignment(3); checked = Qt.binding(() => bar.handler.alignment === 3); } }
            Platform.MenuItem { text: "Align Right"; shortcut: "Ctrl+}"; checkable: true; checked: bar.handler.alignment === 2; onTriggered: { bar.handler.setAlignment(2); checked = Qt.binding(() => bar.handler.alignment === 2); } }
            Platform.MenuSeparator {}
            Platform.MenuItem { text: bar.host.rulerShown ? "Hide Ruler" : "Show Ruler"; shortcut: "Ctrl+R"; onTriggered: bar.host.rulerShown = !bar.host.rulerShown }
        }
        Platform.MenuSeparator {}
        Platform.MenuItem {
            text: bar.rich ? "Make Plain Text" : "Make Rich Text"
            shortcut: "Ctrl+Shift+T"
            onTriggered: bar.rich ? bar.host.askMakePlainText() : bar.handler.makeRichText()
        }
        // The text on pages of the paper Page Setup chose, or across the window again.
        Platform.MenuItem {
            text: bar.handler.wrapToPage ? "Wrap to Window" : "Wrap to Page"
            shortcut: "Ctrl+Shift+W"
            onTriggered: bar.host.toggleWrapToPage()
        }
    }

    Platform.Menu {
        title: "View"

        Platform.MenuItem {
            text: bar.host.rulerShown ? "Hide Ruler" : "Show Ruler"
            enabled: bar.rich
            onTriggered: bar.host.rulerShown = !bar.host.rulerShown
        }
        Platform.MenuItem {
            text: bar.host.formatBarShown ? "Hide Format Bar" : "Show Format Bar"
            enabled: bar.rich
            onTriggered: bar.host.formatBarShown = !bar.host.formatBarShown
        }
    }

    Platform.Menu {
        title: "Window"

        Platform.MenuItem { text: "Minimize"; shortcut: "Ctrl+M"; onTriggered: bar.host.showMinimized() }
        Platform.MenuItem {
            text: "Zoom"
            onTriggered: bar.host.visibility === Window.Maximized ? bar.host.showNormal() : bar.host.showMaximized()
        }
    }

    // Help, always the last menu: the menu bar puts its search field at the top (it finds
    // the other menus' entries), and the app's help after it. WaveOS has no help books, so
    // it says what an app with none says.
    Platform.Menu {
        title: "Help"

        Platform.MenuItem { text: "TextEdit Help"; onTriggered: bar.helpAlert.open() }
    }

    property Alert helpAlert: Alert {
        parent: bar.host.contentItem
        title: "Help isn’t available for TextEdit."
        buttons: ["OK"]
        defaultButton: 0
    }
}
