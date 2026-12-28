pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSPreview
import "markup.js" as Markup

// Get Info: Preview's inspector, at the window's right under the toolbar, the pages beside
// it. Along its top a capsule of five tabs; under it, in rounded cards, what there is to
// know: a PDF's General Info (the file, its pages and their size, the document's title,
// author, maker and dates), Keywords, Encryption, Crop and Annotations; a picture's General
// Info, More Info (its format and colours), Keywords, Crop and Annotations. Measured from
// the design (the figures are in Look).
Item {
    id: panel

    required property var fileFacts
    required property var documentFacts
    required property var annotations
    required property url fileUrl
    required property bool isPdf

    readonly property var facts: fileFacts
    readonly property var doc: documentFacts
    readonly property bool pdf: isPdf
    property int tab: 0

    readonly property var tabs: pdf
        ? [{ symbol: Look.sym("doc"), name: "General Info" }, { symbol: Look.sym("magnifier"), name: "Keywords" },
           { symbol: Look.sym("lock"), name: "Encryption" }, { symbol: Look.sym("crop"), name: "Crop" },
           { symbol: Look.sym("highlighter"), name: "Annotations" }]
        : [{ symbol: Look.sym("doc"), name: "General Info" }, { symbol: Look.sym("photo"), name: "More Info" },
           { symbol: Look.sym("magnifier"), name: "Keywords" }, { symbol: Look.sym("crop"), name: "Crop" },
           { symbol: Look.sym("highlighter"), name: "Annotations" }]
    readonly property string tabName: tabs[tab].name

    // A PDF page's size in centimetres, from its size in points.
    function centimetres(points) {
        const cm = (p) => Math.round(p / 72 * 2.54 * 100) / 100;
        return cm(points.width) + " × " + cm(points.height) + " cm";
    }
    function when(date) {
        return date && !isNaN(date.getTime()) ? date.toLocaleString(Qt.locale(), "d MMM yyyy 'at' HH:mm") : "";
    }

    // The cards of the tab shown: each a list of [label, value]; or a line saying there is
    // nothing to show.
    readonly property var cards: {
        const f = facts;
        if (tabName === "General Info") {
            // The bytes too, where the size is rounded (not "600 bytes (600 bytes)").
            const bytes = Number(f.bytes).toLocaleString(Qt.locale(), "f", 0) + " bytes";
            const size = f.size === bytes || f.size === String(f.bytes) + " bytes" ? f.size : f.size + " (" + bytes + ")";
            if (!pdf)
                return [[["File Name", f.name], ["Document Type", f.kind], ["Where", f.where]],
                        [["Dimensions", f.dimensions], ["File Size", size]],
                        [["Created", f.created], ["Modified", f.modified]]];
            const d = doc || {};
            return [[["File Name", f.name], ["Document Type", f.kind], ["Where", f.where]],
                    [["Page Count", d.pages ? String(d.pages) : ""], ["Page Size", d.pageSize ? centimetres(d.pageSize) : ""], ["File Size", size]],
                    [["Title", d.Title || "-"], ["Author", d.Author || "-"], ["Subject", d.Subject || "-"],
                     ["PDF Producer", d.Producer], ["Content Creator", d.Creator],
                     ["Creation Date", when(d.created)], ["Modification Date", when(d.modified)]]];
        }
        if (tabName === "More Info") {
            const m = shownDetails;
            return [[["Format", m.format], ["Dimensions", f.dimensions], ["Resolution", m.dpi ? m.dpi + " dpi" : ""]],
                    [["Color Depth", m.depth], ["Color Space", m.colourSpace], ["Transparency", m.alpha]]];
        }
        if (tabName === "Keywords") {
            const words = pdf && doc && doc.Keywords ? doc.Keywords.split(/[,;]/).map(w => w.trim()).filter(w => w) : [];
            return words.length > 0 ? [words.map(w => [w, ""])] : [];
        }
        if (tabName === "Encryption")
            // It opened without asking for one.
            return [[["Password to Open", "None"]]];
        // Each annotation: what it is, and where.
        if (tabName === "Annotations") {
            const all = annotations.slice().sort((a, b) => a.page - b.page || a.y - b.y);
            return all.length > 0 ? [all.map(a => [Markup.kindName(a.kind), pdf ? "Page " + (a.page + 1) : ""])] : [];
        }
        if (tabName === "Crop") {
            const page = pdf ? (doc && doc.pageSize ? centimetres(doc.pageSize) : "") : (f.dimensions ? f.dimensions + " pixels" : "");
            return [[[pdf ? "Page Size" : "Picture Size", page], ["Selection", "None"]]];
        }
        return [];
    }
    readonly property string emptyText: tabName === "Keywords" ? "No Keywords" : tabName === "Annotations" ? "No Annotations" : ""
    // More Info reads the picture, so only once it is shown.
    readonly property var shownDetails: tabName === "More Info" ? preview.pictureDetails(fileUrl) : ({})

    width: Look.inspectorWidth

    Rectangle {
        anchors.fill: parent
        color: Tokens.dark ? Look.inspectorBackgroundDark : Look.inspectorBackgroundLight
    }
    Rectangle {
        width: 1
        height: parent.height
        color: Tokens.colors.labelsQuinary
    }

    SegmentedControl {
        id: tabControl
        x: Look.inspectorSideLeft
        y: Look.inspectorTabsTop
        width: parent.width - Look.inspectorSideLeft - Look.inspectorSideRight
        controlSize: Design.Large
        model: panel.tabs.map(t => ({ symbol: t.symbol }))
        currentIndex: panel.tab
        onActivated: (index) => panel.tab = index
    }
    // The tabs are kept on a change of file kind (a picture after a PDF).
    onPdfChanged: tab = 0

    Flickable {
        id: scroller
        y: tabControl.y + tabControl.height + Look.inspectorCardsTop
        width: parent.width
        height: parent.height - y
        contentHeight: cardColumn.implicitHeight + Look.inspectorCardGap
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        T.ScrollBar.vertical: ScrollBar {}

        Column {
            id: cardColumn
            x: Look.inspectorSideLeft
            width: panel.width - Look.inspectorSideLeft - Look.inspectorSideRight
            spacing: Look.inspectorCardGap

            Repeater {
                model: panel.cards.map(card => card.filter(row => row[1] !== undefined && (row[1] !== "" || card.every(r => r[1] === ""))))
                                  .filter(card => card.length > 0)
                delegate: Rectangle {
                    id: card
                    required property var modelData
                    width: cardColumn.width
                    height: rows.implicitHeight
                    radius: Look.inspectorCardRadius
                    color: Tokens.dark ? Qt.rgba(1, 1, 1, 0.05) : Qt.rgba(0, 0, 0, 0.025)

                    Column {
                        id: rows
                        width: parent.width
                        Repeater {
                            model: card.modelData
                            delegate: Item {
                                id: row
                                required property var modelData
                                required property int index
                                readonly property real inner: width - 2 * Look.inspectorRowPadding
                                // A value too long to sit beside its label goes under it.
                                readonly property bool below: valueMeasure.implicitWidth > inner - label.implicitWidth - 16
                                width: rows.width
                                height: below ? Look.inspectorRowPadding + label.height + 4 + value.height + Look.inspectorRowPadding
                                              : Look.inspectorRowHeight

                                Rectangle {
                                    visible: row.index > 0
                                    x: Look.inspectorRowPadding
                                    width: parent.width - x
                                    height: 1
                                    color: Tokens.dark ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(0, 0, 0, 0.05)
                                }
                                Text {
                                    id: label
                                    x: Look.inspectorRowPadding
                                    y: row.below ? Look.inspectorRowPadding : (Look.inspectorRowHeight - height) / 2
                                    width: Math.min(implicitWidth, row.inner)
                                    elide: Text.ElideRight
                                    text: row.modelData[0]
                                    font.pixelSize: Look.inspectorLabelSize
                                    color: Tokens.colors.labelsPrimary
                                }
                                Text {
                                    id: valueMeasure
                                    visible: false
                                    text: row.modelData[1]
                                    font.pixelSize: Look.inspectorValueSize
                                }
                                Text {
                                    id: value
                                    x: row.below ? Look.inspectorRowPadding : label.x + label.width + 16
                                    y: row.below ? label.y + label.height + 4 : (Look.inspectorRowHeight - height) / 2
                                    width: row.below ? row.inner : row.inner - label.width - 16
                                    horizontalAlignment: Text.AlignRight
                                    wrapMode: row.below ? Text.Wrap : Text.NoWrap
                                    maximumLineCount: 3
                                    elide: Text.ElideRight
                                    text: row.modelData[1]
                                    font.pixelSize: Look.inspectorValueSize
                                    color: Tokens.colors.labelsSecondary
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Text {
        visible: panel.cards.length === 0 && panel.emptyText !== ""
        anchors.horizontalCenter: parent.horizontalCenter
        y: scroller.y + 40
        text: panel.emptyText
        font.pixelSize: WindowMetrics.body
        color: Tokens.colors.labelsTertiary
    }
}
