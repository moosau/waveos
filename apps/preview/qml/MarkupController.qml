import QtQuick
import QtQuick.Pdf
import WaveOS.Design
import WaveOSPreview
import "markup.js" as Markup

QtObject {
    required property PreviewPreferences prefs
    required property PreviewNavigation navigation
    required property PdfDocument pdf
    required property PictureEditor pictureEditor
    required property Item colorPanel
    readonly property bool isPdf: navigation.isPdf
    readonly property url fileUrl: navigation.fileUrl
    signal signatureRequested()
    signal openSignatures()
    signal sizeRequested(size original)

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
    readonly property bool markupShown: prefs.markupShown && !navigation.contactSheet
    // The part chosen with Rectangular Selection: { page, x, y, w, h }.
    property var area: null
    readonly property bool adjustingColor: colorPanel.visible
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
    readonly property EditHistory editHistory: EditHistory {}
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
        editHistory.reset();
        area = null;
        clearTextSelection();
    }

    // The history: each step the annotations as they were, and the picture's place in its
    // editor's history.
    function snapshotState() {
        return { annotations: annotations, picture: isPdf ? -1 : pictureEditor.snapshot() };
    }
    function record() {
        editHistory.record(snapshotState());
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
    readonly property bool canUndo: editHistory.canUndo
    readonly property bool canRedo: editHistory.canRedo
    function undo() {
        finishEditing();
        if (canUndo) restoreState(editHistory.undo(snapshotState()));
    }
    function redo() {
        if (canRedo) restoreState(editHistory.redo(snapshotState()));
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
        navigation.forceActiveFocusOnPages();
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
            colorPanel.visible = false;
        }
        Qt.callLater(navigation.refit);
    }
    function showMarkup() {
        if (!prefs.markupShown)
            toggleMarkup();
    }
    // Fill & Sign: the markup toolbar, its signatures open.
    function fillAndSign() {
        showMarkup();
        Qt.callLater(openSignatures);
    }

    // What every new annotation starts as: the styles chosen, who made it, and when.
    function styleBase() {
        return {
            id: Markup.newId(), page: isPdf ? navigation.currentPage : 0,
            color: strokeColour, fill: fillColour, width: strokeWidth,
            author: preview.userName(), date: new Date().toISOString()
        };
    }
    // A box `w` by `h` in the middle of what is shown of the page (or the picture).
    function placeAt(w, h) {
        const page = isPdf ? navigation.currentPage : 0;
        const size = isPdf ? pdf.pagePointSize(page) : pictureEditor.size;
        const view = navigation.pageView();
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
        const size = isPdf ? pdf.pagePointSize(navigation.currentPage) : pictureEditor.size;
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
    function createSignature() { signatureRequested(); }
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
        const size = pdf.pagePointSize(navigation.currentPage);
        selectText(navigation.currentPage, Qt.point(0, 0), Qt.point(size.width, size.height));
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
        colorPanel.open();
    }
    function showAdjustSize() {
        if (isPdf)
            return;
        sizeRequested(pictureEditor.size);
    }
    function startInstantAlpha() {
        if (isPdf)
            return;
        showMarkup();
        setTool("alpha");
    }
}
