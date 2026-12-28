import QtQuick.Pdf

PdfSearchModel {
    // How many were found (the model's count says nothing when it changes in Qt 6.10).
    property int found: 0
    function recount() {
        const before = found;
        found = rowCount();
        Qt.callLater(groupPages);
        // Back to the first match (set afresh, so that its box on the page is found).
        if (found > 0 && (before === 0 || currentResult >= found)) {
            currentResult = -1;
            currentResult = 0;
        }
    }
    onModelReset: recount()
    onRowsInserted: recount()
    onRowsRemoved: recount()
    // The matches on the page being looked at, kept here: read in a binding, the
    // model works the page out again and tells of it, which loops.
    property var pageBoxes: []
    onCurrentPageBoundingPolygonsChanged: pageBoxes = currentPageBoundingPolygons

    // Keep Qt's original match indices for highlighting and Find Next.
    // Reorder only the page summaries displayed in the sidebar.
    property bool ranked: true
    property var summaries: []
    readonly property var pages: ranked ? summaries.slice().sort((a, b) =>
        b.count - a.count || a.page - b.page) : summaries
    readonly property int activePageIndex: pages.findIndex(entry => entry.page === currentPage)
    function groupPages() {
        const groups = [];
        for (let row = 0; row < found; ++row) {
            const at = index(row, 0);
            const page = data(at, PdfSearchModel.Role.Page);
            const last = groups[groups.length - 1];
            if (last && last.page === page) {
                last.count++;
                continue;
            }
            groups.push({ page, row, count: 1,
                before: data(at, PdfSearchModel.Role.ContextBefore),
                after: data(at, PdfSearchModel.Role.ContextAfter) });
        }
        summaries = groups;
    }
}
