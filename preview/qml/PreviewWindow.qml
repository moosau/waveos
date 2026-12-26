pragma ComponentBehavior: Bound
import QtCore
import QtQuick
import QtQuick.Effects
import QtQuick.Dialogs
import QtQuick.Pdf
import WaveOS.Design
import WaveOSPreview
import "markup.js" as Markup

// A Preview window: one PDF or one picture. A PDF has the sidebar at the left (the design
// system's glass, the traffic lights on it) with the pages
// as thumbnails, and the pages on Preview's grey; a picture has no sidebar. Along the top
// the toolbar (PreviewToolbar), and under it, when Markup is on, the markup toolbar
// (MarkupBar). The window draws its own frame, with the kit's corners and shadow.
//
// The window keeps the document's markup (`annotations`, read from the PDF when it opens),
// the text chosen, and the history that Undo and Redo go through. What is changed is saved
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

    // The page shown (the one "Page 1 of 29" counts, framed in the sidebar).
    property int currentPage: 0
    readonly property int pageCount: isPdf ? pdf.pageCount : 1
    // Points to pixels; until it is zoomed, as big as fits.
    property real zoom: 1
    property bool fitting: true
    readonly property bool canZoomIn: zoom < Look.zoomMaximum
    readonly property bool canZoomOut: zoom > Look.zoomMinimum
    // 0 Continuous Scroll, 1 Single Page, 2 Two Pages.
    property int displayMode: prefs.displayMode
    property string sidebarMode: prefs.sidebarMode
    property bool contactSheet: false
    property bool inspectorShown: false
    property string searchText: ""
    // Each page's turn, in degrees (Rotate Left and Right), by page.
    property var turns: ({})
    // This file's bookmarked pages, in order.
    property var bookmarks: []
    readonly property bool isBookmarked: bookmarks.indexOf(currentPage) >= 0

    // ---- markup ----------------------------------------------------------------------
    // Every annotation of the document (src/Annotations.h lists their fields).
    property var annotations: []
    property bool annotationsEdited: false
    readonly property bool edited: annotationsEdited || (!isPdf && pictureEditor.edited)
    // The annotation chosen, and the one whose words are being typed.
    property string selectedId: ""
    readonly property var selectedAnnotation: annotations.find(a => a.id === selectedId) || null
    property string editingId: ""
    // Said as the typing stops, for the words typed to be kept.
    signal editingFinishing()
    // The markup toolbar's tool: select (text), area (Rectangular Selection), sketch, alpha.
    property string tool: isPdf ? "select" : "area"
    // The highlighter: on, chosen text is highlighted (or underlined, or struck through).
    property bool highlighting: false
    readonly property string highlightKind: prefs.highlightKind
    readonly property string highlightColour: prefs.highlightColour
    // The styles the next shape, sketch or text box takes.
    readonly property string strokeColour: prefs.strokeColour
    readonly property string fillColour: prefs.fillColour
    readonly property real strokeWidth: prefs.strokeWidth
    readonly property real textSize: prefs.textSize
    readonly property string textColour: prefs.textColour
    readonly property bool markupShown: prefs.markupShown && !contactSheet
    // The part chosen with Rectangular Selection: { page, x, y, w, h }.
    property var area: null
    readonly property bool adjustingColor: adjustColor.visible
    readonly property bool editorHasMask: !isPdf && pictureEditor.hasMask
    readonly property var signatures: {
        try {
            return JSON.parse(prefs.signatures);
        } catch (e) {
            return [];
        }
    }
    // The text chosen: on which page, from where to where (in points).
    property int selPage: -1
    property point selFrom
    property point selTo
    // What is chosen: its text, and its lines' boxes (Qt PDF reads the page's characters).
    readonly property var textChosen: selPage >= 0 ? preview.textBetween(fileUrl, selPage, selFrom, selTo) : ({})
    readonly property var selectionQuads: textChosen.quads || []
    readonly property string selectedText: textChosen.text || ""
    property var undoStack: []
    property var redoStack: []
    // How far down the pages start: under the toolbar, and the markup toolbar when shown.
    readonly property real topRoom: Look.toolbarHeight + (markupShown ? Look.markupRowHeight : 0)
    // Closing waits for a picture to be converted before it is saved.
    property bool closeAfterSaving: false

    readonly property var panel: Tokens.sidebarLooks.panel
    readonly property bool sidebarShown: isPdf && prefs.showSidebar && !contactSheet
    readonly property real glassRight: sidebarShown ? prefs.sidebarWidth - panel.margin : 0
    readonly property real contentX: glassRight
    // Where the pages end: the window's edge, or the inspector's.
    readonly property real contentRight: width - (inspectorShown ? Look.inspectorWidth : 0)
    readonly property color pageBackground: Tokens.dark ? Look.pageBackgroundDark : Look.pageBackgroundLight
    readonly property color toolbarBackground: Tokens.dark ? Look.pageBackgroundDark : Look.toolbarBackgroundLight

    // A picture's window opens at the picture's size (as large as fits between the menu
    // bar and the Dock), the picture under the toolbar edge to edge, as a picture window
    // opens; a PDF's at the size the last was left at.
    readonly property size openingSize: {
        const picture = preview.pictureSize(startUrl);
        if (picture.width <= 0)
            return Qt.size(prefs.windowWidth, prefs.windowHeight);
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

    Settings {
        id: prefs
        category: "Window"
        property int windowWidth: Look.windowWidth
        property int windowHeight: Look.windowHeight
        property real sidebarWidth: Look.sidebarWidth
        property bool showSidebar: true
        property string sidebarMode: "thumbnails"
        property int displayMode: 0
        // Every file's bookmarks: its URL to the pages, as JSON.
        property string bookmarks: "{}"

        // The markup toolbar, and the styles last chosen, as Preview keeps them.
        property bool markupShown: false
        property string highlightKind: "highlight"
        property string highlightColour: Markup.highlightColours[0].value
        property string strokeColour: "#ff3b30"
        property string fillColour: ""
        property real strokeWidth: 2
        property real textSize: 14
        property string textColour: "#000000"
        // The signatures made with Create Signature: [{ aspect, strokes }], as JSON.
        property string signatures: "[]"
    }

    onClosing: (close) => {
        if (window.isPdf && window.visibility !== Window.Maximized) {
            prefs.windowWidth = window.width;
            prefs.windowHeight = window.height;
        }
        // What was changed is saved as the window closes, as Preview saves it.
        if (window.edited && !window.saveDocument()) {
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

    AppMenuBar {
        host: window
    }

    PdfDocument {
        id: pdf
        source: window.isPdf ? window.fileUrl : ""
        onStatusChanged: {
            if (status === PdfDocument.Ready) {
                window.loadBookmarks();
                window.loadAnnotations();
                window.refit();
            }
        }
    }

    // A picture's editor: Adjust Color, Adjust Size, Instant Alpha, Crop, and saving it.
    PictureEditor {
        id: pictureEditor
        source: window.isPdf ? "" : window.fileUrl
    }

    PdfSearchModel {
        id: search
        document: window.isPdf ? pdf : null
        searchString: window.searchText
        // How many were found (the model's count says nothing when it changes in Qt 6.10).
        property int found: 0
        function recount() {
            const before = found;
            found = rowCount();
            // Back to the first match (set afresh, so that its box on the page is found).
            if (found > 0 && (before === 0 || currentResult >= found)) {
                currentResult = -1;
                currentResult = 0;
            }
        }
        onModelReset: recount()
        onRowsInserted: recount()
        onRowsRemoved: recount()
        onCurrentPageChanged: if (found > 0) window.goToPage(currentPage)
        // The matches on the page being looked at, kept here: read in a binding, the
        // model works the page out again and tells of it, which loops.
        property var pageBoxes: []
        onCurrentPageBoundingPolygonsChanged: pageBoxes = currentPageBoundingPolygons
    }

    // ---- what the toolbar and menus do -------------------------------------------

    function turnOf(page) {
        return turns[page] || 0;
    }
    function rotate(by) {
        // A picture is turned itself, and saved turned, as Preview does.
        if (!isPdf) {
            record();
            bakeMarkup();
            pictureEditor.turn(by);
            return;
        }
        const page = isPdf ? currentPage : 0;
        const next = Object.assign({}, turns);
        next[page] = (((next[page] || 0) + by) % 360 + 360) % 360;
        turns = next;
        if (fitting)
            Qt.callLater(refit);
    }

    function setZoom(value) {
        const clamped = Math.max(Look.zoomMinimum, Math.min(Look.zoomMaximum, value));
        const view = pageView();
        // Keep what is in the middle of the window in its middle.
        let fraction = -1;
        if (view && view.contentHeight > 0)
            fraction = (view.contentY + view.height / 2 - view.originY) / view.contentHeight;
        fitting = false;
        zoom = clamped;
        if (view && fraction >= 0)
            Qt.callLater(() => { view.contentY = view.originY + fraction * view.contentHeight - view.height / 2; view.returnToBounds(); });
    }
    function zoomIn() { setZoom(zoom * Look.zoomStep); }
    function zoomOut() { setZoom(zoom / Look.zoomStep); }
    function actualSize() { setZoom(1); }
    function zoomToFit() {
        fitting = true;
        refit();
    }
    function refit() {
        if (!fitting)
            return;
        const view = pageView();
        if (view)
            zoom = view.fitZoom();
    }
    function pageView() {
        return isPdf ? (contactSheet ? null : pdfLoader.item) : imageLoader.item;
    }

    function goToPage(page) {
        if (!isPdf || pageCount === 0)
            return;
        currentPage = Math.max(0, Math.min(pageCount - 1, page));
        if (pdfLoader.item)
            pdfLoader.item.goToPage(currentPage);
    }
    // The pages were scrolled: the page now in view.
    function pageScrolledTo(page) {
        if (page >= 0 && page !== currentPage)
            currentPage = page;
    }
    function nextPage() { goToPage(currentPage + (displayMode === 2 ? 2 : 1)); }
    function previousPage() { goToPage(currentPage - (displayMode === 2 ? 2 : 1)); }

    function toggleSidebar() {
        contactSheet = false;
        prefs.showSidebar = !prefs.showSidebar;
    }
    function showSidebarMode(mode) {
        contactSheet = false;
        prefs.sidebarMode = mode;
        sidebarMode = mode;
        prefs.showSidebar = true;
    }
    onDisplayModeChanged: {
        prefs.displayMode = displayMode;
        Qt.callLater(() => { refit(); goToPage(currentPage); });
    }
    onSidebarShownChanged: Qt.callLater(refit)
    onInspectorShownChanged: Qt.callLater(refit)
    onWidthChanged: Qt.callLater(refit)
    onHeightChanged: if (displayMode === 1) Qt.callLater(refit)

    function showFind() { toolbar.focusSearch(); }
    function nextResult() {
        if (search.found > 0)
            search.currentResult = (search.currentResult + 1) % search.found;
    }
    function previousResult() {
        if (search.found > 0)
            search.currentResult = (search.currentResult - 1 + search.found) % search.found;
    }
    function forceActiveFocusOnPages() {
        const view = pageView();
        if (view)
            view.forceActiveFocus();
    }

    function loadBookmarks() {
        try {
            bookmarks = JSON.parse(prefs.bookmarks)[fileUrl.toString()] || [];
        } catch (e) {
            bookmarks = [];
        }
    }
    function toggleBookmark() {
        let all = {};
        try {
            all = JSON.parse(prefs.bookmarks);
        } catch (e) {}
        let pages = bookmarks.slice();
        const at = pages.indexOf(currentPage);
        if (at >= 0)
            pages.splice(at, 1);
        else
            pages.push(currentPage);
        pages.sort((a, b) => a - b);
        if (pages.length > 0)
            all[fileUrl.toString()] = pages;
        else
            delete all[fileUrl.toString()];
        prefs.bookmarks = JSON.stringify(all);
        bookmarks = pages;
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
        if (edited && !saveDocument())
            return;
        resetMarkup();
        turns = ({});
        fittedPicture = Qt.size(0, 0);
        fitting = true;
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
        fitting = true;
        refit();
    }

    function showOpenDialog() { openDialog.open(); }

    // ---- markup ------------------------------------------------------------------------

    function loadAnnotations() {
        resetMarkup();
        annotations = preview.readAnnotations(fileUrl);
    }
    function resetMarkup() {
        annotations = [];
        annotationsEdited = false;
        selectedId = "";
        editingId = "";
        undoStack = [];
        redoStack = [];
        area = null;
        clearTextSelection();
    }

    // The history: each step the annotations as they were, and the picture's place in its
    // editor's history.
    function snapshotState() {
        return { annotations: annotations, picture: isPdf ? -1 : pictureEditor.snapshot() };
    }
    function record() {
        undoStack = undoStack.concat([snapshotState()]);
        redoStack = [];
    }
    function beginChange() { record(); }
    function restoreState(state) {
        annotations = state.annotations;
        if (state.picture >= 0)
            pictureEditor.restore(state.picture);
        if (!annotations.find(a => a.id === selectedId))
            selectedId = "";
        editingId = "";
        annotationsEdited = true;
    }
    readonly property bool canUndo: undoStack.length > 0
    readonly property bool canRedo: redoStack.length > 0
    function undo() {
        finishEditing();
        if (!canUndo)
            return;
        const state = undoStack[undoStack.length - 1];
        redoStack = redoStack.concat([snapshotState()]);
        undoStack = undoStack.slice(0, -1);
        restoreState(state);
    }
    function redo() {
        if (!canRedo)
            return;
        const state = redoStack[redoStack.length - 1];
        undoStack = undoStack.concat([snapshotState()]);
        redoStack = redoStack.slice(0, -1);
        restoreState(state);
    }

    function addAnnotation(a, select) {
        record();
        annotations = annotations.concat([a]);
        if (select !== false)
            selectedId = a.id;
        annotationsEdited = true;
    }
    // A change while it is being dragged (the history was kept as it began).
    function replaceAnnotation(a) {
        annotations = annotations.map(b => b.id === a.id ? a : b);
        annotationsEdited = true;
    }
    function updateAnnotation(a) {
        record();
        replaceAnnotation(a);
    }
    function removeAnnotation(id) {
        record();
        annotations = annotations.filter(a => a.id !== id);
        if (selectedId === id)
            selectedId = "";
        if (editingId === id)
            editingId = "";
        annotationsEdited = true;
    }
    // Delete: the annotation chosen, or what Instant Alpha chose.
    function deleteSelection() {
        if (editingId !== "")
            return;
        if (selectedId !== "") {
            removeAnnotation(selectedId);
        } else if (!isPdf && pictureEditor.hasMask) {
            record();
            pictureEditor.removeChosen();
        }
    }
    function setText(id, text) {
        const a = annotations.find(b => b.id === id);
        if (!a || a.text === text)
            return;
        const b = Markup.copy(a);
        b.text = text;
        if (b.kind === "text")
            b.h = preview.textBoxHeight(text, b.size, b.w);
        updateAnnotation(b);
    }
    function finishEditing() {
        if (editingId === "")
            return;
        editingFinishing();
        editingId = "";
        forceActiveFocusOnPages();
    }
    // Escape: whatever is chosen or being done stops.
    function dismiss() {
        if (editingId !== "") {
            finishEditing();
        } else if (!isPdf && pictureEditor.hasMask) {
            pictureEditor.clearChosen();
        } else if (selectedId !== "" || area !== null || selPage >= 0) {
            selectedId = "";
            area = null;
            clearTextSelection();
        } else if (highlighting) {
            highlighting = false;
        }
    }

    function setTool(name) {
        finishEditing();
        tool = name;
        if (name !== "select")
            highlighting = false;
        if (name !== "alpha" && !isPdf)
            pictureEditor.clearChosen();
        if (name !== "area")
            area = null;
        if (name !== "select")
            clearTextSelection();
    }
    function toggleMarkup() {
        prefs.markupShown = !prefs.markupShown;
        if (!prefs.markupShown) {
            setTool(isPdf ? "select" : "area");
            adjustColor.visible = false;
        }
        Qt.callLater(refit);
    }
    function showMarkup() {
        if (!prefs.markupShown)
            toggleMarkup();
    }
    // Fill & Sign: the markup toolbar, its signatures open.
    function fillAndSign() {
        showMarkup();
        Qt.callLater(markupBar.openSignatures);
    }

    // What every new annotation starts as: the styles chosen, who made it, and when.
    function styleBase() {
        return {
            id: Markup.newId(), page: isPdf ? currentPage : 0,
            color: strokeColour, fill: fillColour, width: strokeWidth,
            author: preview.userName(), date: new Date().toISOString()
        };
    }
    // A box `w` by `h` in the middle of what is shown of the page (or the picture).
    function placeAt(w, h) {
        const page = isPdf ? currentPage : 0;
        const size = isPdf ? pdf.pagePointSize(page) : pictureEditor.size;
        const view = pageView();
        let centre = view && view.visibleCentre ? view.visibleCentre(page) : null;
        if (!centre)
            centre = Qt.point(size.width / 2, size.height / 2);
        return {
            page: page,
            x: Math.max(0, Math.min(size.width - w, centre.x - w / 2)),
            y: Math.max(0, Math.min(size.height - h, centre.y - h / 2)),
            w: w, h: h
        };
    }
    // A picture's markup is as big, for its size, as a page's is.
    readonly property real markupScale: isPdf ? 1 : Math.max(1, Math.min(pictureEditor.size.width, pictureEditor.size.height) / 600)
    function afterAdding() {
        if (tool === "sketch" || tool === "alpha")
            setTool(isPdf ? "select" : "area");
        showMarkup();
    }
    function addShape(kind) {
        const side = 100 * markupScale;
        const tall = kind === "line" || kind === "arrow" ? side * 0.6 : kind === "rect" || kind === "roundrect" ? side * 0.7 : side;
        const a = Object.assign(styleBase(), placeAt(side, tall));
        a.width = strokeWidth * markupScale;
        if (kind === "line" || kind === "arrow") {
            a.kind = kind;
            a.points = [0, 1, 1, 0];
            a.fill = "";
        } else if (kind === "star" || kind === "hexagon") {
            a.kind = "polygon";
            a.points = kind === "star" ? Markup.starPoints() : Markup.hexagonPoints();
        } else {
            a.kind = kind;
        }
        // A shape with no colour at all would not be seen.
        if (a.color === "" && a.fill === "")
            a.color = "#ff3b30";
        afterAdding();
        addAnnotation(a);
    }
    function addTextBox() {
        const size = textSize * markupScale;
        const w = 150 * markupScale;
        const h = preview.textBoxHeight("Text", size, w);
        const a = Object.assign(styleBase(), placeAt(w, h));
        a.kind = "text";
        a.text = "Text";
        a.size = size;
        a.textColor = textColour;
        a.border = false;
        a.width = 1;
        afterAdding();
        addAnnotation(a);
        editingId = a.id;
    }
    function addNote() {
        const a = Object.assign(styleBase(), placeAt(20, 20));
        a.kind = "note";
        a.color = "#fce868";
        a.fill = "";
        a.text = "";
        afterAdding();
        addAnnotation(a);
        editingId = a.id;
    }
    function addSignature(index) {
        const s = signatures[index];
        if (!s)
            return;
        const size = isPdf ? pdf.pagePointSize(currentPage) : pictureEditor.size;
        const w = Math.min(isPdf ? 180 : size.width / 3, size.width * 0.6);
        const a = Object.assign(styleBase(), placeAt(w, w / s.aspect));
        a.kind = "ink";
        a.strokes = s.strokes;
        a.color = "#000000";
        a.fill = "";
        a.width = 1.6 * w / 180;
        afterAdding();
        addAnnotation(a);
    }
    function createSignature() { signatureSheet.open(); }
    function keepSignature(signature) {
        prefs.signatures = JSON.stringify(signatures.concat([signature]));
    }
    function removeSignature(index) {
        const all = signatures.slice();
        all.splice(index, 1);
        prefs.signatures = JSON.stringify(all);
    }

    // A style chosen in the markup toolbar: kept for what comes next, and given to the
    // annotation chosen.
    function applyStyle(changes) {
        if (changes.color !== undefined) prefs.strokeColour = changes.color;
        if (changes.fill !== undefined) prefs.fillColour = changes.fill;
        if (changes.width !== undefined) prefs.strokeWidth = changes.width;
        if (changes.size !== undefined) prefs.textSize = changes.size;
        if (changes.textColor !== undefined) prefs.textColour = changes.textColor;
        const a = selectedAnnotation;
        if (!a || Markup.isMarkup(a.kind) || a.kind === "note")
            return;
        const b = Markup.copy(a);
        if (changes.color !== undefined) {
            b.color = changes.color;
            if (b.kind === "text")
                b.border = changes.color !== "";
        }
        if (changes.fill !== undefined && !Markup.isLine(b.kind) && b.kind !== "ink")
            b.fill = changes.fill;
        if (changes.width !== undefined)
            b.width = changes.width * markupScale;
        if (b.kind === "text") {
            if (changes.size !== undefined)
                b.size = changes.size * markupScale;
            if (changes.textColor !== undefined)
                b.textColor = changes.textColor;
            b.h = preview.textBoxHeight(b.text || "", b.size, b.w);
        }
        updateAnnotation(b);
    }

    // ---- text ----------------------------------------------------------------------------

    function selectText(page, from, to) {
        selPage = page;
        selFrom = from;
        selTo = to;
    }
    function clearTextSelection() {
        selPage = -1;
        selFrom = Qt.point(0, 0);
        selTo = Qt.point(0, 0);
    }
    function selectAll() {
        if (!isPdf)
            return;
        const size = pdf.pagePointSize(currentPage);
        selectText(currentPage, Qt.point(0, 0), Qt.point(size.width, size.height));
    }
    // Copy: the text chosen, the part chosen, or the file.
    function copy() {
        if (editingId !== "")
            return;
        if (selPage >= 0 && selectedText !== "") {
            preview.copyText(selectedText);
        } else if (area) {
            if (isPdf)
                preview.copyPageArea(fileUrl, area.page, Qt.rect(area.x, area.y, area.w, area.h));
            else
                pictureEditor.copyArea(Qt.rect(Math.round(area.x), Math.round(area.y), Math.round(area.w), Math.round(area.h)));
        } else {
            preview.copyFile(fileUrl);
        }
    }
    // The text chosen, highlighted (or underlined, or struck through).
    function highlightSelection(kind) {
        const how = kind || highlightKind;
        if (selPage < 0)
            return;
        const quads = selectionQuads;
        if (quads.length === 0)
            return;
        const box = Markup.quadBounds(quads);
        addAnnotation({
            id: Markup.newId(), page: selPage, kind: how,
            color: how === "highlight" ? highlightColour : Markup.lineColour,
            quads: quads, x: box.x, y: box.y, w: box.width, h: box.height,
            text: selectedText.replace(/\s+/g, " ").trim(),
            author: preview.userName(), date: new Date().toISOString()
        }, false);
        clearTextSelection();
    }
    // The highlighter button: text chosen is highlighted at once; otherwise the highlighter
    // is turned on (or off) for the text chosen next.
    function toggleHighlighter() {
        if (!isPdf)
            return;
        if (selPage >= 0 && selectedText !== "") {
            highlightSelection();
            highlighting = true;
        } else {
            highlighting = !highlighting;
        }
        if (highlighting)
            setTool("select");
        // setTool turns the highlighter off for other tools only.
    }
    // The highlighter's menu: a colour, Underline or Strikethrough; given to the highlight
    // chosen, or to the text chosen, and kept for the next.
    function setHighlightStyle(kind, colour) {
        prefs.highlightKind = kind;
        if (colour)
            prefs.highlightColour = colour;
        const a = selectedAnnotation;
        if (a && Markup.isMarkup(a.kind)) {
            const b = Markup.copy(a);
            b.kind = kind;
            b.color = kind === "highlight" ? highlightColour : Markup.lineColour;
            updateAnnotation(b);
            return;
        }
        if (selPage >= 0 && selectedText !== "")
            highlightSelection(kind);
        highlighting = true;
        setTool("select");
    }

    // ---- pictures ------------------------------------------------------------------------

    // A picture's markup drawn into it, before it is turned, cropped or resized.
    function bakeMarkup() {
        if (isPdf || annotations.length === 0)
            return;
        pictureEditor.bake(annotations);
        annotations = [];
        selectedId = "";
        editingId = "";
    }
    function cropToArea() {
        if (isPdf || !area)
            return;
        record();
        bakeMarkup();
        pictureEditor.crop(Qt.rect(Math.round(area.x), Math.round(area.y), Math.round(area.w), Math.round(area.h)));
        area = null;
    }
    function showAdjustColor() {
        if (isPdf)
            return;
        showMarkup();
        adjustColor.open();
    }
    function showAdjustSize() {
        if (isPdf)
            return;
        adjustSize.original = pictureEditor.size;
        adjustSize.open();
    }
    function startInstantAlpha() {
        if (isPdf)
            return;
        showMarkup();
        setTool("alpha");
    }

    // ---- saving ----------------------------------------------------------------------------

    // Saves what was changed: into the PDF, or the picture (to `target` instead, for a
    // copy). False if it was not saved (an alert says why, or asks first).
    function saveDocument(target) {
        finishEditing();
        if (isPdf) {
            if (!target && !annotationsEdited)
                return true;
            const error = preview.saveAnnotations(fileUrl, annotations, target || fileUrl);
            if (error !== "") {
                saveFailed.message = error;
                saveFailed.open();
                return false;
            }
            if (!target)
                annotationsEdited = false;
            return true;
        }
        if (!target && !edited)
            return true;
        if (!target && pictureEditor.needsConversion()) {
            convertAlert.open();
            return false;
        }
        return savePicture(target || "");
    }
    function savePicture(target) {
        if (adjustColor.visible)
            adjustColor.finish();
        const saved = pictureEditor.save(annotations, target);
        if (saved.toString() === "") {
            saveFailed.message = "The picture couldn’t be written.";
            saveFailed.open();
            return false;
        }
        annotations = [];
        annotationsEdited = false;
        selectedId = "";
        undoStack = [];
        redoStack = [];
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

            // The window's own background, with a hole where the sidebar's glass is: in a
            // window in use the desktop shows through the glass, blurred, and round it is the
            // window's colour, as in every window with a sidebar.
            WindowBackground {
                anchors.fill: parent
                sidebar: sidebar
            }

            // Preview's grey, where the pages lie: from the sidebar's edge to the window's.
            Rectangle {
                x: window.contentX
                width: parent.width - x
                height: parent.height
                color: window.pageBackground
            }

            Item {
                id: pages
                x: window.contentX
                width: window.contentRight - x
                height: parent.height

                Loader {
                    id: pdfLoader
                    anchors.fill: parent
                    active: window.isPdf && pdf.status === PdfDocument.Ready && !window.contactSheet
                    sourceComponent: PdfView {
                        host: window
                        document: pdf
                        searchModel: search
                    }
                    onLoaded: {
                        window.refit();
                        item.forceActiveFocus();
                        Qt.callLater(() => window.goToPage(window.currentPage));
                    }
                }
                Loader {
                    id: sheetLoader
                    anchors.fill: parent
                    active: window.isPdf && pdf.status === PdfDocument.Ready && window.contactSheet
                    sourceComponent: ContactSheet {
                        host: window
                        document: pdf
                    }
                    onLoaded: item.forceActiveFocus()
                }
                Loader {
                    id: imageLoader
                    anchors.fill: parent
                    active: !window.isPdf
                    sourceComponent: ImageView {
                        host: window
                        editor: pictureEditor
                    }
                    onLoaded: item.forceActiveFocus()
                }

                Text {
                    visible: window.isPdf && pdf.status === PdfDocument.Error
                    anchors.centerIn: parent
                    width: parent.width - 80
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    text: "The file “" + window.fileName + "” couldn’t be opened."
                    font.pixelSize: 13
                    color: Tokens.colors.labelsSecondary
                }
            }

            // The scroll edge: what scrolls under the toolbar fades into it. Over a
            // picture it ends at the toolbar's foot, where the picture starts.
            Rectangle {
                x: window.contentX
                width: parent.width - x
                height: window.topRoom + (window.isPdf ? Look.edgeFade * 0.25 : 0)
                gradient: Gradient {
                    GradientStop { position: 0; color: window.toolbarBackground }
                    GradientStop { position: window.isPdf ? 0.62 : 0.9; color: Qt.rgba(window.toolbarBackground.r, window.toolbarBackground.g, window.toolbarBackground.b, window.isPdf ? 0.86 : 1) }
                    GradientStop { position: 1; color: Qt.rgba(window.toolbarBackground.r, window.toolbarBackground.g, window.toolbarBackground.b, window.isPdf ? 0 : 1) }
                }
            }

            Sidebar {
                id: sidebar
                visible: window.sidebarShown
                width: prefs.sidebarWidth
                height: parent.height
                host: window
                document: pdf
                searchModel: search
            }

            PreviewToolbar {
                id: toolbar
                host: window
                width: parent.width
                contentX: window.contentX
            }

            MarkupBar {
                id: markupBar
                visible: window.markupShown
                host: window
                x: window.contentX
                y: Look.toolbarHeight
                width: window.contentRight - x
            }

            AdjustColor {
                id: adjustColor
                host: window
                editor: pictureEditor
                x: window.contentRight - width - 12
                y: window.topRoom + 8
            }

            WindowControls {
                x: Look.controlsX
                y: Look.controlsCentre - height / 2
            }

            InfoPanel {
                visible: window.inspectorShown
                host: window
                x: window.contentRight
                y: window.topRoom
                height: parent.height - y
            }

            // Dragging the sidebar's edge makes it wider or narrower.
            MouseArea {
                visible: window.sidebarShown
                x: window.glassRight - 3
                y: Look.toolbarHeight
                width: 8
                height: parent.height - y
                cursorShape: Qt.SplitHCursor
                property real pressX: 0
                property real startWidth: 0
                onPressed: (mouse) => {
                    pressX = mapToItem(content, mouse.x, 0).x;
                    startWidth = prefs.sidebarWidth;
                }
                onPositionChanged: (mouse) => {
                    if (!pressed)
                        return;
                    const now = mapToItem(content, mouse.x, 0).x;
                    prefs.sidebarWidth = Math.max(Look.sidebarMinimumWidth, Math.min(Look.sidebarMaximumWidth, startWidth + now - pressX));
                }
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

    // Keys the menus do not carry: Delete takes away what is chosen, Escape lets it go;
    // Return takes away what Instant Alpha chose.
    Shortcut {
        sequences: [StandardKey.Delete, "Backspace"]
        onActivated: window.deleteSelection()
    }
    Shortcut {
        sequence: "Escape"
        onActivated: window.dismiss()
    }
    Shortcut {
        sequences: ["Return", "Enter"]
        enabled: !window.isPdf && pictureEditor.hasMask
        onActivated: {
            window.record();
            pictureEditor.removeChosen();
        }
    }

    SignatureSheet {
        id: signatureSheet
        parent: window.contentItem
        onSigned: (signature) => {
            window.keepSignature(signature);
            window.addSignature(window.signatures.length - 1);
        }
    }

    AdjustSize {
        id: adjustSize
        parent: window.contentItem
        onResized: (w, h) => {
            window.record();
            window.bakeMarkup();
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
            } else if (!pictureEditor.exportPdf(window.annotations, selectedFile)) {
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
