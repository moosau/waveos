pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Pdf
import WaveOS.Design
import WaveOSPreview

// The pages of a PDF on Preview's grey: one under another (Continuous Scroll), one at a
// time (Single Page) or side by side in twos (Two Pages), each white with a faint edge. The first lies under the toolbar, which fades
// what scrolls under it. Zoom is the host's (points to pixels); at first, and until it is
// zoomed, the pages are as wide as the window allows. On each page lies its markup
// (MarkupLayer), where text is chosen and annotations drawn.
ListView {
    id: view
    Accessible.role: Accessible.Document
    Accessible.name: qsTr("%1, page %2 of %3").arg(navigation.fileName).arg(navigation.currentPage + 1).arg(navigation.pageCount)

    required property PreviewNavigation navigation
    required property MarkupController markup
    required property PdfDocument document
    required property PdfMatches searchModel

    readonly property real zoom: navigation.zoom
    readonly property int mode: navigation.displayMode
    readonly property int count: document.pageCount
    // Set while the view itself moves to a page, so as not to take the page back from
    // where it scrolls through on the way.
    property bool going: false

    // The pages in a row of the view.
    function rowPages(row) {
        if (mode === 1)
            return [navigation.currentPage];
        if (mode === 2)
            return row * 2 + 1 < count ? [row * 2, row * 2 + 1] : [row * 2];
        return [row];
    }
    function rowOf(page) {
        return mode === 2 ? Math.floor(page / 2) : mode === 1 ? 0 : page;
    }
    function pageSize(page) {
        const size = document.pagePointSize(page);
        return navigation.turnOf(page) % 180 !== 0 ? Qt.size(size.height, size.width) : size;
    }
    // The zoom at which the widest row is as wide as the room (and, for Single Page, the
    // page as tall as it too).
    function fitZoom() {
        if (count === 0)
            return 1;
        const first = pageSize(0);
        const across = mode === 2 && count > 1 ? first.width + pageSize(1).width + Look.pageSpacing : first.width;
        const room = width - Look.pageMarginLeft - Look.pageMarginRight;
        let zoom = room / across;
        if (mode === 1)
            zoom = Math.min(zoom, (height - navigation.topRoom - 2 * Look.pageMarginTop) / first.height);
        return Math.max(Look.zoomMinimum, zoom);
    }

    function goToPage(page) {
        going = true;
        positionViewAtIndex(rowOf(page), ListView.Beginning);
        contentY -= navigation.topRoom + Look.pageMarginTop;
        contentY = Math.max(originY - topMargin, contentY);
        going = false;
    }

    // The middle of what is shown of a page, in its points (where a shape or a signature is
    // put); null if the page is not laid out.
    function visibleCentre(page) {
        const row = itemAtIndex(rowOf(page));
        if (!row)
            return null;
        const sheet = row.pageItem(page);
        if (!sheet)
            return null;
        const p = sheet.pageArea.mapFromItem(view, width / 2, navigation.topRoom + (height - navigation.topRoom) / 2);
        return Qt.point(p.x / zoom, p.y / zoom);
    }

    // The page in the window's upper third: the one "Page 1 of 29" counts.
    function pageInView() {
        if (mode === 1)
            return navigation.currentPage;
        const row = indexAt(contentX + width / 2, contentY + navigation.topRoom + (height - navigation.topRoom) / 3);
        if (row < 0)
            return navigation.currentPage;
        return rowPages(row)[0];
    }
    onContentYChanged: if (!going) navigation.pageScrolledTo(pageInView())
    // The markup toolbar shown or hidden: the pages move down or up with the room above
    // them, keeping what was in view.
    property real lastTopMargin: topMargin
    onTopMarginChanged: {
        const by = topMargin - lastTopMargin;
        lastTopMargin = topMargin;
        going = true;
        contentY -= by;
        going = false;
    }

    model: count === 0 ? 0 : mode === 1 ? 1 : mode === 2 ? Math.ceil(count / 2) : count
    spacing: Look.pageSpacing
    topMargin: navigation.topRoom + Look.pageMarginTop
    bottomMargin: Look.pageMarginTop
    clip: false
    boundsBehavior: Flickable.StopAtBounds
    flickableDirection: Flickable.AutoFlickIfNeeded
    contentWidth: Math.max(width, widestRow + Look.pageMarginLeft + Look.pageMarginRight)
    reuseItems: true
    cacheBuffer: 1200
    focus: true

    readonly property real widestRow: {
        if (count === 0)
            return 0;
        const first = pageSize(0);
        const across = mode === 2 && count > 1 ? first.width + pageSize(1).width + Look.pageSpacing : first.width;
        return across * zoom;
    }

    ScrollBar.vertical: ScrollBar {
        topPadding: view.navigation.topRoom
    }
    ScrollBar.horizontal: ScrollBar {}

    delegate: Item {
        id: row

        required property int index
        readonly property var pages: view.rowPages(index)

        width: view.contentWidth
        height: line.height

        function pageItem(page) {
            for (let i = 0; i < line.children.length; ++i)
                if (line.children[i].page === page && line.children[i].pageArea !== undefined)
                    return line.children[i];
            return null;
        }

        Row {
            id: line
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Look.pageSpacing

            Repeater {
                model: row.pages
                delegate: Page {
                    required property int modelData
                    page: modelData
                }
            }
        }
    }

    // A page: white, with Preview's faint edge, drawn at the zoom (and sharp for the
    // screen's pixels); turned as the host has it turned.
    component Page: Rectangle {
        id: sheet

        property int page
        // The page unturned, at the zoom: where its markup lies.
        readonly property Item pageArea: upright
        readonly property size points: view.document.pagePointSize(page)
        readonly property int turn: view.navigation.turnOf(page)
        readonly property bool sideways: turn % 180 !== 0

        width: Math.round((sideways ? points.height : points.width) * view.zoom)
        height: Math.round((sideways ? points.width : points.height) * view.zoom)
        color: "white"

        Item {
            id: upright
            anchors.centerIn: parent
            width: sheet.points.width * view.zoom
            height: sheet.points.height * view.zoom
            rotation: sheet.turn

            PdfPageImage {
                anchors.fill: parent
                document: view.document
                currentFrame: sheet.page
                asynchronous: true
                fillMode: Image.Stretch
                // Rendered in steps of 128 pixels, not again at every pixel of a resize.
                sourceSize.width: Math.ceil(upright.width * Screen.devicePixelRatio / 128) * 128
                sourceSize.height: Math.ceil(upright.width * Screen.devicePixelRatio / 128) * 128 * sheet.points.height / sheet.points.width
            }

            // Every match on the page being looked at, faintly; the one looked at, below, brightly.
            Repeater {
                model: view.searchModel && view.searchModel.found > 0 && view.searchModel.currentPage === sheet.page ? view.searchModel.pageBoxes : []
                delegate: Rectangle {
                    required property var modelData
                    readonly property rect box: {
                        let x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9;
                        for (let i = 0; i < modelData.length; ++i) {
                            const p = modelData[i];
                            x0 = Math.min(x0, p.x); y0 = Math.min(y0, p.y);
                            x1 = Math.max(x1, p.x); y1 = Math.max(y1, p.y);
                        }
                        return modelData.length > 0 ? Qt.rect(x0, y0, x1 - x0, y1 - y0) : Qt.rect(0, 0, 0, 0);
                    }
                    x: box.x * view.zoom - 1
                    y: box.y * view.zoom
                    width: box.width * view.zoom + 2
                    height: box.height * view.zoom
                    radius: 2
                    color: Qt.rgba(1, 0.86, 0, 0.3)
                }
            }

            // The search result being looked at, on its page.
            Rectangle {
                readonly property rect box: view.searchModel ? view.searchModel.currentResultBoundingRect : Qt.rect(0, 0, 0, 0)
                visible: !!view.searchModel && view.searchModel.found > 0 && view.searchModel.currentPage === sheet.page && box.width > 0
                x: box.x * view.zoom - 2
                y: box.y * view.zoom - 1
                width: box.width * view.zoom + 4
                height: box.height * view.zoom + 2
                radius: 3
                color: Qt.rgba(1, 0.85, 0, 0.45)
                border.width: 1
                border.color: Qt.rgba(0.85, 0.65, 0, 0.8)
            }

            // The page's markup, and what the pointer does on it.
            MarkupLayer {
                anchors.fill: parent
                host: view.markup
                page: sheet.page
                zoom: view.zoom
            }
        }

        // Its corners, rounded: a ring in the grey round the pages whose inside is the page's
        // shape. It reaches less far out than the pages are apart.
        Rectangle {
            anchors.fill: parent
            anchors.margins: -border.width
            color: "transparent"
            radius: Look.pageCorner + border.width
            border.width: 5
            border.color: view.navigation.pageBackground
        }
        Rectangle {
            anchors.fill: parent
            color: "transparent"
            radius: Look.pageCorner
            border.width: 1
            border.color: Tokens.dark ? Look.pageEdgeDark : Look.pageEdgeLight
        }
    }

    // ⌘ and the wheel zoom (Ctrl, as everywhere on WaveOS); a pinch too.
    WheelHandler {
        acceptedModifiers: Qt.ControlModifier
        onWheel: (event) => {
            if (event.angleDelta.y > 0)
                view.navigation.zoomIn();
            else if (event.angleDelta.y < 0)
                view.navigation.zoomOut();
        }
    }
    PinchHandler {
        target: null
        property real start: 1
        onActiveChanged: if (active) start = view.zoom
        onActiveScaleChanged: if (active) view.navigation.setZoom(start * activeScale)
    }

    Keys.onPressed: (event) => {
        const pageStep = height - navigation.topRoom - 40;
        const bottom = contentHeight + originY - height + bottomMargin;
        const top = originY - topMargin;
        switch (event.key) {
        case Qt.Key_Down:
            contentY = Math.min(bottom, contentY + 40);
            break;
        case Qt.Key_Up:
            contentY = Math.max(top, contentY - 40);
            break;
        case Qt.Key_Space:
        case Qt.Key_PageDown:
            if (mode === 1 || contentY >= bottom - 1)
                view.navigation.nextPage();
            else
                contentY = Math.min(bottom, contentY + pageStep);
            break;
        case Qt.Key_PageUp:
            if (mode === 1 || contentY <= top + 1)
                view.navigation.previousPage();
            else
                contentY = Math.max(top, contentY - pageStep);
            break;
        case Qt.Key_Right:
            if (contentWidth > width)
                contentX = Math.min(contentWidth - width, contentX + 40);
            else
                view.navigation.nextPage();
            break;
        case Qt.Key_Left:
            if (contentWidth > width)
                contentX = Math.max(0, contentX - 40);
            else
                view.navigation.previousPage();
            break;
        case Qt.Key_Home:
            view.navigation.goToPage(0);
            break;
        case Qt.Key_End:
            view.navigation.goToPage(count - 1);
            break;
        default:
            return;
        }
        event.accepted = true;
    }
}
