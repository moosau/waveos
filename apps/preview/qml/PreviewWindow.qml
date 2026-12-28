pragma ComponentBehavior: Bound
import QtCore
import QtQuick
import QtQuick.Effects
import QtQuick.Dialogs
import QtQuick.Pdf
import WaveOS.Design
import WaveOSPreview

// A Preview window: one PDF or one picture. A PDF has the sidebar at the left (the design
// system's glass, the traffic lights on it) with the pages
// as thumbnails, and the pages on Preview's grey; a picture has no sidebar. Along the top
// the toolbar (PreviewToolbar), and under it, when Markup is on, the markup toolbar
// (MarkupBar). The window draws its own frame, with the kit's corners and shadow.
//
// MarkupController keeps the annotations and undo history. The window coordinates
// saving changes
// when the window closes (or with File > Save): into the PDF, as annotations every PDF
// reader shows, or into the picture.
Window {
    id: window

    // The file it opens.
    required property string startUrl
    // The file shown, by which Preview finds the window a file is open in. A picture's
    // window can go on to the pictures beside it (Next and Previous Image).
    property url fileUrl: startUrl
    readonly property bool isPdf: preview.isPdf(fileUrl)
    readonly property string fileName: decodeURIComponent(fileUrl.toString().replace(/^.*\//, ""))
    readonly property var fileFacts: preview.fileFacts(fileUrl)
    readonly property var documentFacts: isPdf && pdf.status === PdfDocument.Ready ? ({
        "pages": pdf.pageCount, "Title": pdf.title, "Author": pdf.author, "Subject": pdf.subject,
        "Keywords": pdf.keywords, "Creator": pdf.creator, "Producer": pdf.producer,
        "created": pdf.creationDate, "modified": pdf.modificationDate, "pageSize": pdf.pagePointSize(0)
    }) : null

    // Closing waits for a picture to be converted before it is saved.
    property bool closeAfterSaving: false

    // A picture's window opens at the picture's size (as large as fits between the menu
    // bar and the Dock), the picture under the toolbar edge to edge, as a picture window
    // opens; a PDF's at the size the last was left at.
    readonly property size openingSize: {
        const picture = preview.pictureSize(startUrl);
        if (picture.width <= 0)
            return Qt.size(Math.min(prefs.windowWidth, Screen.desktopAvailableWidth),
                           Math.min(prefs.windowHeight, Screen.desktopAvailableHeight));
        // The window manager puts it in the middle of the screen (a program cannot place
        // its windows on Wayland): it is only as tall as fits there between the two.
        // (the room under the menu bar's).
        const middle = (Look.menuBarHeight + Screen.desktopAvailableHeight) / 2;
        const tall = 2 * Math.min(middle - Look.pictureWindowTop, Screen.desktopAvailableHeight - Look.pictureWindowBottom - middle);
        const room = Qt.size(Screen.desktopAvailableWidth * Look.pictureWindowMost, tall - Look.toolbarHeight);
        const scale = Math.min(1, room.width / picture.width, room.height / picture.height);
        return Qt.size(Math.max(Look.windowMinimumWidth, Math.round(picture.width * scale)),
                       Math.max(Look.windowMinimumHeight, Math.round(picture.height * scale) + Look.toolbarHeight));
    }

    title: fileName
    width: openingSize.width
    height: openingSize.height
    minimumWidth: Look.windowMinimumWidth
    minimumHeight: Look.windowMinimumHeight
    visible: true
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"

    PreviewPreferences { id: prefs }
    PreviewNavigation {
        id: navigation
        prefs: prefs
        fileName: window.fileName
        fileUrl: window.fileUrl
        isPdf: window.isPdf
        document: pdf
        pdfView: workspace.pdfView
        imageView: workspace.imageView
        onPreviousImage: window.previousImage()
        onNextImage: window.nextImage()
        onPictureReady: window.pictureReady()
        onNextResult: window.nextResult()
        onPreviousResult: window.previousResult()
        onRotate: degrees => window.rotate(degrees)
    }
    MarkupController {
        id: markup
        navigation: navigation
        prefs: prefs
        pictureEditor: pictureEditor
        pdf: pdf
        colorPanel: workspace.colorPanel
        onOpenSignatures: workspace.openSignatures()
        onSignatureRequested: signatureSheet.open()
        onSizeRequested: original => {
            adjustSize.original = original;
            adjustSize.open();
        }
    }

    onClosing: (close) => {
        if (window.isPdf && window.visibility !== Window.Maximized) {
            prefs.windowWidth = window.width;
            prefs.windowHeight = window.height;
        }
        // What was changed is saved as the window closes, as Preview saves it.
        if (markup.edited && !window.saveDocument()) {
            close.accepted = false;
            window.closeAfterSaving = true;
        }
    }

    Binding {
        target: Tokens
        property: "dark"
        value: forcedAppearance === "dark"
        when: forcedAppearance === "dark" || forcedAppearance === "light"
    }

    Alert {
        id: shortcuts
        parent: window.contentItem
        title: qsTr("Preview shortcuts")
        message: qsTr("Ctrl+F   Find in a PDF\nCtrl+G   Next match\nCtrl+Shift+G   Previous match\nCtrl+D   Bookmark this page")
        buttons: [qsTr("OK")]
        defaultButton: 0
    }

    AppMenuBar {
        onShowFind: window.showFind()
        onExportAsPdf: window.exportAsPdf()
        onSaveDocument: window.saveDocument()
        onShowOpenDialog: window.showOpenDialog()
        onCloseRequested: window.close()
        onMinimizeRequested: window.showMinimized()
        onZoomRequested: window.visibility === Window.Maximized ? window.showNormal() : window.showMaximized()
        onHelpRequested: shortcuts.open()
        navigation: navigation
        markup: markup
    }

    PdfDocument {
        id: pdf
        source: window.isPdf ? window.fileUrl : ""
        onStatusChanged: {
            if (status === PdfDocument.Ready) {
                navigation.loadBookmarks();
                markup.loadAnnotations();
                navigation.refit();
            }
        }
    }

    // A picture's editor: Adjust Color, Adjust Size, Instant Alpha, Crop, and saving it.
    PictureEditor {
        id: pictureEditor
        source: window.isPdf ? "" : window.fileUrl
    }

    PdfMatches {
        id: search
        document: window.isPdf ? pdf : null
        searchString: navigation.searchText
        onCurrentPageChanged: if (found > 0) navigation.goToPage(currentPage)
    }

    // ---- what the toolbar and menus do -------------------------------------------

    function rotate(by) {
        // A picture is turned itself, and saved turned, as Preview does.
        if (!isPdf) {
            markup.record();
            markup.bakeMarkup();
            pictureEditor.turn(by);
            return;
        }
        const page = isPdf ? navigation.currentPage : 0;
        const next = Object.assign({}, navigation.turns);
        next[page] = (((next[page] || 0) + by) % 360 + 360) % 360;
        navigation.turns = next;
        if (navigation.fitting)
            Qt.callLater(navigation.refit);
    }

    onWidthChanged: Qt.callLater(navigation.refit)
    onHeightChanged: if (navigation.displayMode === 1) Qt.callLater(navigation.refit)

    function showFind() { workspace.focusSearch(); }
    function nextResult() {
        if (search.found > 0)
            search.currentResult = (search.currentResult + 1) % search.found;
    }
    function previousResult() {
        if (search.found > 0)
            search.currentResult = (search.currentResult - 1 + search.found) % search.found;
    }
    // A picture: the ones beside it in its folder.
    function stepImage(by) {
        if (isPdf)
            return;
        const all = preview.siblingImages(fileUrl);
        const at = all.indexOf(fileUrl.toString());
        if (at < 0 || all.length < 2)
            return;
        // The one shown is saved first, as it would be on closing.
        if (markup.edited && !saveDocument())
            return;
        markup.resetMarkup();
        navigation.turns = ({});
        fittedPicture = Qt.size(0, 0);
        navigation.fitting = true;
        fileUrl = all[(at + by + all.length) % all.length];
    }
    function nextImage() { stepImage(1); }
    function previousImage() { stepImage(-1); }
    // A picture was drawn: fitted to the window when it is a new one, or a new size (not
    // each time an edit draws it again).
    property size fittedPicture: Qt.size(0, 0)
    function pictureReady() {
        const size = pictureEditor.size;
        if (size.width === fittedPicture.width && size.height === fittedPicture.height)
            return;
        fittedPicture = size;
        navigation.fitting = true;
        navigation.refit();
    }

    function showOpenDialog() { openDialog.open(); }

    // ---- saving ----------------------------------------------------------------------------

    // Saves what was changed: into the PDF, or the picture (to `target` instead, for a
    // copy). False if it was not saved (an alert says why, or asks first).
    function saveDocument(target) {
        markup.finishEditing();
        if (isPdf) {
            if (!target && !markup.annotationsEdited)
                return true;
            const error = preview.saveAnnotations(fileUrl, markup.annotations, target || fileUrl);
            if (error !== "") {
                saveFailed.message = error;
                saveFailed.open();
                return false;
            }
            if (!target)
                markup.annotationsEdited = false;
            return true;
        }
        if (!target && !markup.edited)
            return true;
        if (!target && pictureEditor.needsConversion()) {
            convertAlert.open();
            return false;
        }
        return savePicture(target || "");
    }
    function savePicture(target) {
        if (workspace.colorPanel.visible)
            workspace.colorPanel.finish();
        const saved = pictureEditor.save(markup.annotations, target);
        if (saved.toString() === "") {
            saveFailed.message = "The picture couldn’t be written.";
            saveFailed.open();
            return false;
        }
        markup.annotations = [];
        markup.annotationsEdited = false;
        markup.selectedId = "";
        markup.editHistory.reset();
        if (saved.toString() !== fileUrl.toString())
            fileUrl = saved;
        return true;
    }
    function exportAsPdf() {
        exportDialog.selectedFile = fileUrl.toString().replace(/\.[^./]*$/, "") + (isPdf ? " copy.pdf" : ".pdf");
        exportDialog.open();
    }

    // ---- the window ----------------------------------------------------------------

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

    PreviewWorkspace {
        id: workspace
        navigation: navigation
        markup: markup
        fileFacts: window.fileFacts
        documentFacts: window.documentFacts
        preferences: prefs
        documentModel: pdf
        findModel: search
        editorModel: pictureEditor
    }

    // Every edge and corner resizes the window.
    ResizeEdges { anchors.fill: parent; thickness: Look.resizeEdge }

    // Keys the menus do not carry: Delete takes away what is chosen, Escape lets it go;
    // Return takes away what Instant Alpha chose.
    Shortcut {
        sequences: [StandardKey.Delete, "Backspace"]
        onActivated: markup.deleteSelection()
    }
    Shortcut {
        sequence: "Escape"
        onActivated: markup.dismiss()
    }
    Shortcut {
        sequences: ["Return", "Enter"]
        enabled: !window.isPdf && pictureEditor.hasMask
        onActivated: {
            markup.record();
            pictureEditor.removeChosen();
        }
    }

    SignatureSheet {
        id: signatureSheet
        parent: window.contentItem
        onSigned: (signature) => {
            markup.keepSignature(signature);
            markup.addSignature(markup.signatures.length - 1);
        }
    }

    AdjustSize {
        id: adjustSize
        parent: window.contentItem
        onResized: (w, h) => {
            markup.record();
            markup.bakeMarkup();
            pictureEditor.resize(w, h);
        }
    }

    Alert {
        id: saveFailed
        parent: window.contentItem
        title: "The document “" + window.fileName + "” couldn’t be saved."
        buttons: ["OK"]
        onButtonClicked: window.closeAfterSaving = false
    }

    // A see-through picture cannot be a JPEG: it is saved as a PNG beside it, if asked.
    Alert {
        id: convertAlert
        parent: window.contentItem
        title: "Convert “" + window.fileName + "” to PNG?"
        message: "Part of this picture is now see-through, which a " + window.fileName.replace(/^.*\./, "").toUpperCase()
                 + " picture can’t be. It will be saved as a PNG picture beside it."
        buttons: ["Convert", "Cancel"]
        onButtonClicked: (index) => {
            if (index === 0 && window.savePicture(pictureEditor.convertedUrl().toString()) && window.closeAfterSaving)
                Qt.callLater(window.close);
            window.closeAfterSaving = false;
        }
    }

    FileDialog {
        id: exportDialog
        title: "Export as PDF"
        fileMode: FileDialog.SaveFile
        defaultSuffix: "pdf"
        nameFilters: ["PDF (*.pdf)"]
        onAccepted: {
            if (window.isPdf) {
                if (selectedFile.toString() === window.fileUrl.toString())
                    window.saveDocument();
                else
                    window.saveDocument(selectedFile);
            } else if (!pictureEditor.exportPdf(markup.annotations, selectedFile)) {
                saveFailed.message = "The PDF couldn’t be written.";
                saveFailed.open();
            }
        }
    }

    FileDialog {
        id: openDialog
        title: "Open"
        fileMode: FileDialog.OpenFiles
        currentFolder: preview.picturesFolder()
        nameFilters: ["Documents and Pictures (*.pdf *.png *.jpg *.jpeg *.gif *.webp *.bmp *.tif *.tiff *.heic *.heif *.avif *.svg *.ico)", "All files (*)"]
        onAccepted: {
            for (const url of selectedFiles)
                preview.openDocument(url.toString());
        }
    }
}
