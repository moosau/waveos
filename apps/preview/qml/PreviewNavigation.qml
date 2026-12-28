import QtQuick
import QtQuick.Pdf
import WaveOS.Design
import WaveOSPreview

QtObject {
    required property PreviewPreferences prefs
    required property bool isPdf
    required property url fileUrl
    required property string fileName
    required property PdfDocument document
    required property Item pdfView
    required property Item imageView
    signal previousImage()
    signal nextImage()
    signal pictureReady()
    signal nextResult()
    signal previousResult()
    signal rotate(int degrees)

    // The page shown (the one "Page 1 of 29" counts, framed in the sidebar).
    property int currentPage: 0
    readonly property int pageCount: isPdf ? document.pageCount : 1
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

    // How far down the pages start: under the toolbar, and the markup toolbar when shown.
    readonly property bool finding: isPdf && !contactSheet && searchText.length > 0
    readonly property real topRoom: Look.toolbarHeight + (finding ? Look.markupRowHeight : 0) + (prefs.markupShown && !contactSheet ? Look.markupRowHeight : 0)
    readonly property bool sidebarShown: isPdf && prefs.showSidebar && !contactSheet
    readonly property color pageBackground: Tokens.dark ? Look.pageBackgroundDark : Look.pageBackgroundLight

    function turnOf(page) {
        return turns[page] || 0;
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
            Qt.callLater(() => {
                if (!view || view !== pageView()) return;
                view.contentY = view.originY + fraction * view.contentHeight - view.height / 2;
                view.returnToBounds();
            });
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
        return isPdf ? (contactSheet ? null : pdfView) : imageView;
    }

    function goToPage(page) {
        if (!isPdf || pageCount === 0)
            return;
        currentPage = Math.max(0, Math.min(pageCount - 1, page));
        if (pdfView)
            pdfView.goToPage(currentPage);
    }
    // The pages were scrolled: the page now in view.
    function pageScrolledTo(page) {
        if (page >= 0 && page < pageCount && page !== currentPage)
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
}
