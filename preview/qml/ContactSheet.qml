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

    required property var host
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
    currentIndex: host.currentPage

    // The file's name over the pages, with its disclosure.
    Text {
        parent: sheet.contentItem
        x: 6
        y: -Look.sheetTop + Look.toolbarHeight + 6
        text: "⌄  " + sheet.host.fileName
        font.pixelSize: 11
        font.weight: Font.DemiBold
        color: Tokens.colors.labelsSecondary
    }

    delegate: Item {
        id: cell

        required property int index
        readonly property size points: sheet.document.pagePointSize(index)
        readonly property bool chosen: index === sheet.host.currentPage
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
                font.pixelSize: 11
                color: cell.chosen ? "white" : Tokens.colors.labelsPrimary
            }
        }

        TapHandler {
            onTapped: sheet.host.currentPage = cell.index
            onDoubleTapped: {
                sheet.host.contactSheet = false;
                sheet.host.goToPage(cell.index);
            }
        }
    }

    Keys.onReturnPressed: {
        host.contactSheet = false;
        host.goToPage(host.currentPage);
    }
    Keys.onRightPressed: host.currentPage = Math.min(document.pageCount - 1, host.currentPage + 1)
    Keys.onLeftPressed: host.currentPage = Math.max(0, host.currentPage - 1)
}
