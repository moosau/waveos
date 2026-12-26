pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import QtQuick.Dialogs
import WaveOS.Design
import WaveOSTextEdit

// A TextEdit window: one document. Along the top, in the window's own colour, the traffic
// lights and the document's name after them and, for rich text, the format bar; under them
// the ruler, then the text, across the window or on pages (Wrap to Page). A plain text
// document has neither format bar nor ruler. The window draws its own frame, with the
// kit's corners and shadow. Its Spelling and Grammar, Fonts and Colours panels
// are windows of their own over it.
Window {
    id: window

    // The file it opens, or "" for a new document.
    required property string startUrl
    // The document's file, by which TextEdit finds the window a file is open in.
    readonly property url fileUrl: handler.fileUrl

    property bool rulerShown: true
    property bool formatBarShown: true
    property bool finding: false
    // A save asked for by closing: the window closes once it is saved.
    property bool closeAfterSave: false
    property bool forceClose: false

    readonly property bool rich: handler.richText
    readonly property bool showsFormatBar: rich && formatBarShown
    readonly property bool showsRuler: rich && rulerShown
    readonly property real bandHeight: Look.titleRowHeight + (showsFormatBar ? Look.formatRowHeight : 0)
    readonly property real rulerY: bandHeight + 1
    readonly property real findY: rulerY + (showsRuler ? Look.rulerHeight : 0)
    readonly property real textY: findY + (finding ? Look.findBarHeight : 0)
    readonly property bool canUndo: edit.canUndo
    readonly property bool canRedo: edit.canRedo
    readonly property bool hasSelection: edit.selectionStart !== edit.selectionEnd
    readonly property Palette colors: Tokens.colors
    // Format > Wrap to Page: the paper's size, and where the pages are across the window
    // (in the middle, or at the side when the window is narrower than they are).
    readonly property bool wrapToPage: handler.wrapToPage
    readonly property real pageWidth: handler.page.width
    readonly property real pageHeight: handler.page.height
    readonly property real pageX: Math.max(Look.pageSide, (flick.width - pageWidth) / 2)
    // The pages together, each with the room under it (the text's layout ends where the
    // text does, not at its last page's foot).
    readonly property real pagesHeight: handler.pageCount * (pageHeight + Look.pageGap)
    // The link colour, light and dark.
    readonly property color linkColor: Tokens.dark ? "#419cff" : "#0068da"

    title: handler.fileName + (handler.modified ? " — Edited" : "")
    width: Look.windowWidth
    height: Look.windowHeight
    minimumWidth: Look.windowMinimumWidth
    minimumHeight: Look.windowMinimumHeight
    visible: true
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"

    Binding {
        target: Tokens
        property: "dark"
        value: forcedAppearance === "dark"
        when: forcedAppearance === "dark" || forcedAppearance === "light"
    }

    DocumentHandler {
        id: handler

        document: edit.textDocument
        cursorPosition: edit.cursorPosition
        selectionStart: edit.selectionStart
        selectionEnd: edit.selectionEnd
        linkColor: window.linkColor
        smartQuotes: textEdit.smartQuotes
        smartDashes: textEdit.smartDashes
        smartLinks: textEdit.smartLinks
        textReplacement: textEdit.textReplacement
        replacements: textEdit.replacements
        onLoaded: {
            edit.cursorPosition = 0;
            flick.contentY = 0;
        }
        onFailed: (title, message) => {
            errorAlert.title = title;
            errorAlert.message = message;
            errorAlert.open();
        }
    }

    // The document's spelling, marked as it is typed (Spelling.h).
    readonly property SpellChecker spelling: spellChecker
    SpellChecker {
        id: spellChecker

        document: edit.textDocument
        active: textEdit.checkSpellingWhileTyping
        cursorPosition: edit.cursorPosition
    }

    Component.onCompleted: {
        if (startUrl === "" || !handler.load(startUrl)) {
            handler.untitledName = textEdit.nextUntitledName();
            handler.newDocument(true);
        }
        edit.forceActiveFocus();
    }

    onClosing: (close) => {
        if (handler.modified && !forceClose) {
            close.accepted = false;
            saveAlert.open();
        }
    }

    AppMenuBar {
        host: window
        handler: handler
    }

    // ---- what the menus do ---------------------------------------------------------

    function undo() { edit.undo(); }
    function redo() { edit.redo(); }
    function cut() { edit.cut(); }
    function copy() { edit.copy(); }
    function paste() {
        if (rich)
            edit.paste();
        else
            pasteAndMatchStyle();
    }
    function pasteAndMatchStyle() {
        edit.cursorPosition = handler.insertPlain("");
        edit.forceActiveFocus();
    }
    function deleteSelection() { edit.remove(edit.selectionStart, edit.selectionEnd); }
    function selectAll() {
        edit.forceActiveFocus();
        edit.selectAll();
    }

    function showOpenDialog() { openDialog.open(); }
    // Opens a file: in this window if it holds a new document nothing has been typed in,
    // otherwise in a window of its own.
    function openFile(url) {
        if (handler.fileUrl.toString() === "" && !handler.modified && edit.length === 0)
            handler.load(url);
        else
            textEdit.openDocument(url.toString());
    }
    function saveDocument() {
        if (handler.fileUrl.toString() === "") {
            showSaveDialog();
            return;
        }
        if (handler.save() && closeAfterSave) {
            forceClose = true;
            window.close();
        }
        closeAfterSave = false;
    }
    function showSaveDialog() {
        const name = handler.fileName.replace(/\.[^.]*$/, "");
        saveDialog.selectedFile = textEdit.documentsFolder() + "/" + name + (rich ? ".rtf" : ".txt");
        saveDialog.open();
    }
    function revertDocument() { revertAlert.open(); }
    function askMakePlainText() { plainAlert.open(); }

    function showFind() {
        finding = true;
        if (hasSelection && findBar.text === "")
            findBar.text = handler.selectedText();
        findBar.focusField();
    }
    function hideFind() {
        finding = false;
        edit.forceActiveFocus();
    }
    function findNext() {
        if (findBar.text === "") {
            showFind();
            return;
        }
        const at = handler.find(findBar.text, Math.max(edit.selectionStart, edit.selectionEnd), false, false);
        if (at >= 0)
            edit.select(at, at + findBar.text.length);
    }
    function findPrevious() {
        if (findBar.text === "") {
            showFind();
            return;
        }
        const at = handler.find(findBar.text, Math.min(edit.selectionStart, edit.selectionEnd), true, false);
        if (at >= 0)
            edit.select(at, at + findBar.text.length);
    }
    function useSelectionForFind() {
        findBar.text = handler.selectedText();
    }

    // ---- spelling ------------------------------------------------------------------

    // The next misspelt word after the selection, selected: {start, end, word}, or an
    // empty map when there is none.
    function findMisspelling() {
        const found = spelling.nextMisspelling(Math.max(edit.selectionStart, edit.selectionEnd));
        if (found.word !== undefined) {
            edit.select(found.start, found.end);
            flick.ensureVisible(edit.positionToRectangle(found.start));
        }
        return found;
    }
    // Check Document Now: the next misspelt word is selected.
    function checkDocumentNow() {
        findMisspelling();
        edit.forceActiveFocus();
    }
    function showSpellingPanel() {
        if (!spellingPanel.visible)
            spellingPanel.findNext();
        spellingPanel.show();
        spellingPanel.raise();
        spellingPanel.requestActivate();
    }
    // Puts `text` in place of the misspelt word `found` ({start, end, word}).
    function useGuess(found, text) {
        if (found.word === undefined)
            return;
        edit.cursorPosition = handler.replaceText(found.start, found.end, text);
        edit.forceActiveFocus();
    }

    // A right click: on a misspelt word, the word is selected and its guesses are shown
    // first; elsewhere the insertion point goes there, unless the click is in the
    // selection, which stays.
    function showTextMenu(x, y) {
        const at = edit.positionAt(x, y);
        const from = Math.min(edit.selectionStart, edit.selectionEnd);
        const to = Math.max(edit.selectionStart, edit.selectionEnd);
        const found = spelling.misspellingAt(at);
        if (found.word !== undefined) {
            edit.select(found.start, found.end);
            textMenu.misspelling = found;
            textMenu.guesses = spelling.suggestions(found.word).slice(0, Look.contextGuesses);
        } else {
            if (from === to || at < from || at > to)
                edit.cursorPosition = at;
            textMenu.misspelling = {};
            textMenu.guesses = [];
        }
        const point = edit.mapToItem(window.contentItem, x, y);
        const w = textMenu.implicitWidth - textMenu.roomLeft - textMenu.roomRight;
        const h = textMenu.implicitHeight - textMenu.roomTop - textMenu.roomBottom;
        // Opened at the pointer; one that would reach past the window's foot is moved up as
        // far as it has to be (the window manager cuts short a menu past the screen's edge,
        // and in a window of its own TextEdit knows the window's edges, not the screen's).
        let px = point.x;
        let py = point.y;
        if (px + w > window.width - 6)
            px = Math.max(6, px - w);
        py = Math.max(6, Math.min(py, window.height - 6 - h));
        textMenu.popupUnder(window.contentItem, px, py);
    }

    // Where a right click in the window not in use was: the menu opens there once the
    // window is active (looked for a few times a second, for up to a second).
    property point menuWaiting
    Timer {
        id: menuTimer

        property int tries: 0
        interval: 100
        repeat: true
        onTriggered: {
            if (window.active) {
                stop();
                window.showTextMenu(window.menuWaiting.x, window.menuWaiting.y);
            } else if (++tries >= 10) {
                stop();
            }
        }
    }

    TextContextMenu {
        id: textMenu
        host: window
    }

    // ---- fonts, colours, pages and printing ----------------------------------------

    readonly property DocumentHandler documentHandler: handler
    readonly property bool colorsShown: colorsPanel.visible

    function showFonts() {
        fontsPanel.show();
        fontsPanel.raise();
    }
    function showColors() {
        colorsPanel.show();
        colorsPanel.raise();
    }
    function toggleWrapToPage() {
        handler.setWrapToPage(!handler.wrapToPage, Look.pageGap);
    }
    function showExportDialog() {
        const name = handler.fileName.replace(/\.[^.]*$/, "");
        exportDialog.selectedFile = textEdit.documentsFolder() + "/" + name + ".pdf";
        exportDialog.open();
    }

    FontsPanel {
        id: fontsPanel
        host: window
        transientParent: window
        visible: false
    }
    ColorsPanel {
        id: colorsPanel
        host: window
        transientParent: window
        visible: false
    }

    FileDialog {
        id: exportDialog

        title: "Export as PDF"
        fileMode: FileDialog.SaveFile
        currentFolder: textEdit.documentsFolder()
        defaultSuffix: "pdf"
        nameFilters: ["PDF (*.pdf)"]
        onAccepted: handler.exportPdf(selectedFile)
    }
    SpellingPanel {
        id: spellingPanel
        host: window
        transientParent: window
        visible: false
    }

    // ---- the window ----------------------------------------------------------------

    // The kit's window shadow (its wide shadow and the hairline round the window), drawn
    // by the window manager.
    readonly property color shadowColor: Tokens.windowShadow[0].color
    readonly property color hairlineColor: (Tokens.dark ? Tokens.shadowsDarkSecondary : Tokens.windowShadow)[1].color
    WindowShadow {
        window: window
        shown: window.visibility !== Window.Maximized && window.visibility !== Window.FullScreen
        radius: Tokens.windowRadius
        blur: Tokens.windowShadow[0].blur
        offset: Tokens.windowShadow[0].y
        strength: window.shadowColor.a
        edge: window.hairlineColor.a
    }

    Item {
        id: frame

        anchors.fill: parent

        readonly property real radius: window.visibility === Window.Maximized || window.visibility === Window.FullScreen ? 0 : Tokens.windowRadius

        Rectangle {
            id: shape

            anchors.fill: parent
            radius: frame.radius
            visible: false
            layer.enabled: true
        }

        Item {
            id: content

            anchors.fill: parent
            layer.enabled: frame.radius > 0
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: shape
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1
            }

            // The page: a document's background, darker than the window in Dark.
            Rectangle {
                anchors.fill: parent
                color: window.colors.textBackground
            }

            Flickable {
                id: flick

                y: window.textY
                width: parent.width
                height: parent.height - y
                // On pages, the pages and the room round them; else the text, as wide as the
                // window.
                contentWidth: window.wrapToPage ? Math.max(width, window.pageWidth + 2 * Look.pageSide) : width
                contentHeight: window.wrapToPage
                    ? edit.y + window.pagesHeight - Look.pageGap + Look.pageSide
                    : edit.height
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                ScrollBar.vertical: ScrollBar {}
                ScrollBar.horizontal: ScrollBar {}

                // `r` in the text's own coordinates.
                function ensureVisible(r) {
                    const top = r.y + edit.y;
                    if (contentY >= top)
                        contentY = top;
                    else if (contentY + height <= top + r.height)
                        contentY = top + r.height - height;
                }

                // Wrap to Page: the pages on a grey ground, each the paper's size with a
                // hairline round it, as many as the text takes.
                Rectangle {
                    visible: window.wrapToPage
                    width: flick.contentWidth
                    height: flick.contentHeight
                    color: Qt.tint(window.colors.textBackground, window.colors.labelsQuaternary)

                    Repeater {
                        model: window.wrapToPage ? handler.pageCount : 0

                        Rectangle {
                            required property int index

                            x: window.pageX - 1
                            y: Look.pageSide + index * (window.pageHeight + Look.pageGap) - 1
                            width: window.pageWidth + 2
                            height: window.pageHeight + 2
                            color: window.colors.textBackground
                            border.width: 1
                            border.color: window.colors.labelsQuaternary
                        }
                    }
                }

                TextEdit {
                    id: edit

                    // What is written in it a screen reader asks for itself.
                    Accessible.role: Accessible.EditableText
                    Accessible.name: "Document"
                    Accessible.multiLine: true

                    x: window.wrapToPage ? window.pageX : 0
                    y: window.wrapToPage ? Look.pageSide : 0
                    width: window.wrapToPage ? window.pageWidth : flick.width
                    height: window.wrapToPage ? window.pagesHeight : Math.max(implicitHeight, flick.height)
                    // On pages the paper's margins are the document's own (DocumentHandler).
                    leftPadding: window.wrapToPage ? 0 : Look.textInset
                    rightPadding: window.wrapToPage ? 0 : Look.textInset
                    topPadding: window.wrapToPage ? 0 : Look.textTop
                    bottomPadding: window.wrapToPage ? 0 : Look.textTop
                    onWidthChanged: if (window.wrapToPage) Qt.callLater(handler.refreshPage)
                    wrapMode: TextEdit.Wrap
                    // A tab past a paragraph's tab stops goes on 28 at a time.
                    tabStopDistance: 28
                    textFormat: TextEdit.RichText
                    selectByMouse: true
                    persistentSelection: true
                    focus: true
                    color: Tokens.dark ? window.colors.graysWhite : window.colors.graysBlack
                    selectionColor: window.active
                        ? Qt.rgba(window.colors.accent.r, window.colors.accent.g, window.colors.accent.b, 0.3)
                        : Qt.rgba(window.colors.controlFill.r, window.colors.controlFill.g, window.colors.controlFill.b, 0.14)
                    selectedTextColor: color
                    font.family: window.rich ? Look.richFontFamily : Look.plainFontFamily
                    font.pixelSize: window.rich ? Look.richFontSize : Look.plainFontSize
                    onCursorRectangleChanged: flick.ensureVisible(cursorRectangle)

                    // Plain text takes no formatting from what is pasted. A character typed
                    // goes past Edit > Substitutions first (DocumentHandler.typeCharacter).
                    Keys.onPressed: (event) => {
                        if (event.matches(StandardKey.Paste) && !window.rich) {
                            window.pasteAndMatchStyle();
                            event.accepted = true;
                            return;
                        }
                        const isReturn = event.key === Qt.Key_Return || event.key === Qt.Key_Enter;
                        if (event.text.length === 1 && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))
                                && (event.text >= " " || isReturn)) {
                            // A return by its character code: Qt's QML compiler writes a return
                            // in a string here into C++ it cannot compile.
                            const at = handler.typeCharacter(isReturn ? String.fromCharCode(13) : event.text);
                            if (at >= 0) {
                                edit.cursorPosition = at;
                                event.accepted = true;
                            }
                        }
                    }

                    // A right click: the text's menu.
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.RightButton
                        onPressed: (mouse) => {
                            edit.forceActiveFocus();
                            // A window not in use is made active first: a menu opened as it
                            // becomes so is closed again at once.
                            if (window.active) {
                                window.showTextMenu(mouse.x, mouse.y);
                            } else {
                                window.menuWaiting = Qt.point(mouse.x, mouse.y);
                                window.requestActivate();
                                menuTimer.tries = 0;
                                menuTimer.restart();
                            }
                        }
                    }

                    // ⌘-click (Ctrl) follows a link.
                    TapHandler {
                        acceptedModifiers: Qt.ControlModifier
                        onTapped: (point) => {
                            const link = edit.linkAt(point.position.x, point.position.y);
                            if (link !== "")
                                Qt.openUrlExternally(link);
                        }
                    }
                    HoverHandler {
                        id: hover

                        cursorShape: (hover.point.modifiers & Qt.ControlModifier)
                                     && edit.linkAt(hover.point.position.x, hover.point.position.y) !== ""
                                     ? Qt.PointingHandCursor : Qt.IBeamCursor
                    }
                }
            }

            // The misspelt words' red dots, over the part of the text in view.
            SpellingMarks {
                x: flick.x
                y: flick.y
                width: flick.width
                height: flick.height
                checker: spellChecker
                origin: Qt.point(edit.x + edit.leftPadding - flick.contentX, edit.y + edit.topPadding - flick.contentY)
                color: window.colors.accentsRed
            }

            FindBar {
                id: findBar

                visible: window.finding
                y: window.findY
                width: parent.width
                matches: window.finding ? (edit.length, handler.count(text, false)) : 0
                onNext: window.findNext()
                onPrevious: window.findPrevious()
                onDone: window.hideFind()
            }

            Ruler {
                visible: window.showsRuler
                y: window.rulerY
                width: parent.width
                height: Look.rulerHeight
                handler: handler
                // On pages, the ruler measures the page's text from its left margin.
                origin: window.wrapToPage ? window.pageX - flick.contentX + handler.page.left : Look.textInset
                textWidth: window.wrapToPage ? window.pageWidth - handler.page.left - handler.page.right
                                             : width - 2 * Look.textInset
            }

            // The band: title row and format bar, in the window's colour.
            Rectangle {
                id: band

                width: parent.width
                height: window.bandHeight
                color: window.colors.windowBackground

                WindowMover {
                    anchors.fill: parent
                }

                DocumentTitle {
                    // Its name starts 103 in: the icon before it, when there is one, at 84.
                    x: iconName !== "" ? Look.titleX : Look.titleX + Look.proxyIconSize + Look.proxyIconSpacing
                    y: Look.controlsCentre - height / 2
                    text: handler.fileName
                    iconName: handler.iconName
                    edited: handler.modified
                }

                WindowControls {
                    x: Look.controlsX
                    y: Look.controlsCentre - height / 2
                    padding: 0
                    spacing: Look.controlsSpacing
                }

                FormatBar {
                    visible: window.showsFormatBar
                    x: Look.formatX
                    y: Look.formatCentre - height / 2
                    handler: handler
                    onDone: edit.forceActiveFocus()
                }
            }
            Rectangle {
                y: band.height
                width: parent.width
                height: 1
                color: window.colors.labelsQuaternary
            }
        }

        // The line just inside a dark window (none in Light).
        Rectangle {
            anchors.fill: parent
            radius: frame.radius
            color: "transparent"
            border.width: 1
            border.color: Tokens.colors.windowRim
        }
    }

    // Every edge and corner resizes the window.
    ResizeEdges { anchors.fill: parent; thickness: Look.resizeEdge }

    // ---- dialogs and alerts --------------------------------------------------------

    FileDialog {
        id: openDialog

        title: "Open"
        fileMode: FileDialog.OpenFile
        currentFolder: textEdit.documentsFolder()
        nameFilters: ["Text documents (*.rtf *.txt *.text *.html *.htm *.md *.markdown *.log)", "All files (*)"]
        onAccepted: window.openFile(selectedFile)
    }

    FileDialog {
        id: saveDialog

        title: "Save"
        fileMode: FileDialog.SaveFile
        currentFolder: textEdit.documentsFolder()
        defaultSuffix: window.rich ? "rtf" : "txt"
        nameFilters: window.rich
            ? ["Rich Text Document (*.rtf)", "Web Page (*.html *.htm)", "OpenDocument Text (*.odt)", "Markdown (*.md)", "Plain Text (*.txt)"]
            : ["Plain Text (*.txt)", "Rich Text Document (*.rtf)", "Markdown (*.md)"]
        onAccepted: {
            let url = selectedFile.toString();
            if (!/\/[^\/]*\.[^\/.]+$/.test(url)) {
                const extensions = selectedNameFilter.extensions;
                url += "." + (extensions && extensions.length > 0 && extensions[0] !== "*" ? extensions[0] : defaultSuffix);
            }
            if (handler.saveAs(url) && window.closeAfterSave) {
                window.forceClose = true;
                window.close();
            }
            window.closeAfterSave = false;
        }
        onRejected: window.closeAfterSave = false
    }

    Alert {
        id: saveAlert

        parent: window.contentItem
        title: "Do you want to save the changes made to the document “" + handler.fileName + "”?"
        message: "Your changes will be lost if you don’t save them."
        buttons: ["Save", "Don’t Save", "Cancel"]
        defaultButton: 0
        onButtonClicked: (index) => {
            if (index === 0) {
                window.closeAfterSave = true;
                window.saveDocument();
            } else if (index === 1) {
                window.forceClose = true;
                window.close();
            }
        }
    }
    Alert {
        id: plainAlert

        parent: window.contentItem
        title: "Convert this document to plain text?"
        message: "Making a rich text document plain will lose all text styles (such as fonts and colors)."
        buttons: ["Cancel", "OK"]
        defaultButton: 1
        onButtonClicked: (index) => {
            if (index === 1)
                handler.makePlainText();
        }
    }
    Alert {
        id: revertAlert

        parent: window.contentItem
        title: "Revert to the last saved version of “" + handler.fileName + "”?"
        message: "Your current changes will be lost."
        buttons: ["Cancel", "Revert"]
        defaultButton: 1
        onButtonClicked: (index) => {
            if (index === 1)
                handler.revert();
        }
    }
    Alert {
        id: errorAlert

        parent: window.contentItem
        buttons: ["OK"]
    }
}
