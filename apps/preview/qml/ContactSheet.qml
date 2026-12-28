pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Pdf
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSPreview

// The contact sheet: every page at once, small, in rows under the file's name, in place of
// the pages. The page shown has a grey frame and its number on an accent pill; a double
// click opens it in the pages again.
GridView {
    id: sheet

    required property PreviewNavigation navigation
    required property PdfDocument document

    topMargin: Look.sheetTop
    bottomMargin: 16
    leftMargin: Look.sheetSide
    rightMargin: Look.sheetSide
    cellWidth: Math.max(Look.sheetCellWidth, (width - 2 * Look.sheetSide) / Math.max(1, Math.floor((width - 2 * Look.sheetSide) / Look.sheetCellWidth)))
    cellHeight: Look.sheetCellHeight
    model: document.pageCount
    clip: false
    boundsBehavior: Flickable.StopAtBounds
    T.ScrollBar.vertical: ScrollBar {
        topPadding: Look.toolbarHeight
    }
    focus: true
    currentIndex: navigation.currentPage

    // The file's name over the pages, with its disclosure.
    Text {
        parent: sheet.contentItem
        x: 6
        y: -Look.sheetTop + Look.toolbarHeight + 6
        text: "⌄  " + sheet.navigation.fileName
        font.pixelSize: WindowMetrics.caption
        font.weight: Font.DemiBold
        color: Tokens.colors.labelsSecondary
    }

    delegate: Item {
        id: cell
        Accessible.role: Accessible.ListItem
        Accessible.name: qsTr("Page %1").arg(cell.index + 1)
        Accessible.selected: cell.chosen
        Accessible.onPressAction: sheet.openPage(cell.index)

        required property int index
        readonly property size points: sheet.document.pagePointSize(index)
        readonly property bool chosen: index === sheet.navigation.currentPage
        readonly property real pageWidth: points.width >= points.height ? Look.sheetPageWidth * 1.3 : Look.sheetPageWidth
        readonly property real pageHeight: pageWidth * points.height / points.width

        width: sheet.cellWidth
        height: sheet.cellHeight

        Rectangle {
            visible: cell.chosen
            anchors.centerIn: page
            width: page.width + 12
            height: page.height + 12
            radius: 8
            color: "transparent"
            border.width: 4
            border.color: Tokens.colors.labelsQuaternary
        }

        Rectangle {
            id: page
            anchors.horizontalCenter: parent.horizontalCenter
            y: 90 - height
            width: cell.pageWidth
            height: cell.pageHeight
            color: "white"
            border.width: 1
            border.color: Tokens.dark ? Look.pageEdgeDark : Look.pageEdgeLight

            PdfPageImage {
                anchors.fill: parent
                anchors.margins: 1
                document: sheet.document
                currentFrame: cell.index
                asynchronous: true
                sourceSize.width: width * Screen.devicePixelRatio
                sourceSize.height: height * Screen.devicePixelRatio
            }
        }

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 104 - height / 2
            width: Math.max(16, number.implicitWidth + 8)
            height: 15
            radius: 4
            color: cell.chosen ? Tokens.colors.accent : "transparent"
            Text {
                id: number
                anchors.centerIn: parent
                text: cell.index + 1
                font.pixelSize: WindowMetrics.caption
                color: cell.chosen ? "white" : Tokens.colors.labelsPrimary
            }
        }

        TapHandler {
            onTapped: sheet.navigation.currentPage = cell.index
            onDoubleTapped: sheet.openPage(cell.index)
        }
    }

    function openPage(page) {
        navigation.contactSheet = false;
        navigation.goToPage(page);
    }
    Keys.onReturnPressed: openPage(navigation.currentPage)
    Keys.onEnterPressed: openPage(navigation.currentPage)
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Home || event.key === Qt.Key_End) {
            navigation.currentPage = event.key === Qt.Key_Home ? 0 : Math.max(0, document.pageCount - 1);
            event.accepted = true;
        }
    }
    Keys.onDownPressed: navigation.currentPage = Math.min(document.pageCount - 1, navigation.currentPage + Math.max(1, Math.floor(width / cellWidth)))
    Keys.onUpPressed: navigation.currentPage = Math.max(0, navigation.currentPage - Math.max(1, Math.floor(width / cellWidth)))
    Keys.onRightPressed: navigation.currentPage = Math.min(document.pageCount - 1, navigation.currentPage + 1)
    Keys.onLeftPressed: navigation.currentPage = Math.max(0, navigation.currentPage - 1)
}
