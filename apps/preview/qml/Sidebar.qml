pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import QtQuick.Pdf
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSPreview
import "markup.js" as Markup

// Preview's sidebar: the design system's sidebar panel (its Liquid Wave inside the
// window's edge), showing what the sidebar button's menu chose: the pages as thumbnails
// (the one shown framed in the accent colour, its number white on the frame's foot), the
// table of contents, the highlights and notes, or the bookmarks; while searching, what was
// found. The traffic lights are the window's, laid over the panel's top.
SidebarPanel {
    id: sidebar

    required property PreviewNavigation navigation
    required property MarkupController markup
    required property PdfDocument document
    required property PdfMatches searchModel

    readonly property string mode: navigation.searchText !== "" ? "search" : navigation.sidebarMode
    readonly property real inner: width - 2 * look.margin

    showsControls: false

    // Room above, where the traffic lights and the sidebar button are.
    Item {
        width: parent.width
        height: Look.toolbarHeight - sidebar.look.margin - sidebar.look.padding[0]
        WindowMover {
            anchors.fill: parent
        }
    }

    Item {
        width: parent.width
        height: sidebar.height - Look.toolbarHeight

        // ---- Thumbnails --------------------------------------------------------
        ListView {
            id: thumbnails

            visible: sidebar.mode === "thumbnails"
            anchors.fill: parent
            // Starting above the toolbar's foot, so that the first page's frame is not cut.
            anchors.topMargin: -12
            topMargin: Look.thumbnailTop - Look.toolbarHeight + 12
            bottomMargin: 16
            clip: true
            model: sidebar.document.pageCount
            cacheBuffer: 2000
            boundsBehavior: Flickable.StopAtBounds
            T.ScrollBar.vertical: ScrollBar {}
            currentIndex: sidebar.navigation.currentPage
            highlightFollowsCurrentItem: false
            // Page sizes and the sidebar width settle after the model attaches.
            // Keep the selected thumbnail visible after that initial relayout.
            function revealPage() {
                if (!visible || width <= 0 || count === 0 || currentIndex < 0)
                    return;
                forceLayout();
                if (currentIndex === 0)
                    contentY = originY - topMargin;
                else
                    positionViewAtIndex(currentIndex, ListView.Contain);
            }
            onCurrentIndexChanged: Qt.callLater(revealPage)
            onCountChanged: Qt.callLater(revealPage)
            onWidthChanged: Qt.callLater(revealPage)
            onVisibleChanged: Qt.callLater(revealPage)
            Component.onCompleted: Qt.callLater(revealPage)

            delegate: Item {
                id: cell

                required property int index
                readonly property size points: sidebar.document.pagePointSize(index)
                readonly property int turn: sidebar.navigation.turnOf(index)
                readonly property bool sideways: turn % 180 !== 0
                readonly property bool chosen: index === sidebar.navigation.currentPage
                readonly property real pageWidth: thumbnails.width - 2 * Look.thumbnailSide
                readonly property real ratio: sideways ? points.width / points.height : points.height / points.width
                readonly property real pageHeight: Math.round(pageWidth * ratio)

                width: thumbnails.width
                height: Look.thumbnailFrameTop + pageHeight + Look.thumbnailSpacing - Look.thumbnailFrameTop

                // The frame round the page shown.
                Rectangle {
                    visible: cell.chosen
                    x: Look.thumbnailSide - Look.thumbnailFrameSide
                    y: -Look.thumbnailFrameTop
                    width: cell.pageWidth + 2 * Look.thumbnailFrameSide
                    height: Look.thumbnailFrameTop + cell.pageHeight + Look.thumbnailFrameFoot
                    radius: Look.thumbnailFrameRadius
                    color: sidebar.windowActive ? Tokens.colors.accent : Tokens.colors.labelsTertiary
                }

                // The page's shape, its corners rounded.
                Rectangle {
                    id: pageShape
                    width: cell.pageWidth
                    height: cell.pageHeight
                    radius: Look.thumbnailCorner
                    visible: false
                    layer.enabled: true
                }
                Rectangle {
                    id: page
                    x: Look.thumbnailSide
                    width: cell.pageWidth
                    height: cell.pageHeight
                    color: "white"
                    layer.enabled: true
                    layer.effect: MultiEffect {
                        maskEnabled: true
                        maskSource: pageShape
                        maskThresholdMin: 0.5
                        maskSpreadAtMin: 1
                    }

                    PdfPageImage {
                        anchors.centerIn: parent
                        width: cell.sideways ? parent.height : parent.width
                        height: cell.sideways ? parent.width : parent.height
                        rotation: cell.turn
                        document: sidebar.document
                        currentFrame: cell.index
                        asynchronous: true
                        sourceSize.width: width * Screen.devicePixelRatio
                        sourceSize.height: height * Screen.devicePixelRatio

                        // The page's markup, small.
                        MarkupLayer {
                            anchors.fill: parent
                            host: sidebar.markup
                            page: cell.index
                            zoom: width / Math.max(1, cell.points.width)
                            interactive: false
                        }
                    }
                    Rectangle {
                        visible: !cell.chosen
                        anchors.fill: parent
                        color: "transparent"
                        radius: Look.thumbnailCorner
                        border.width: 1
                        border.color: Tokens.dark ? Look.pageEdgeDark : Look.pageEdgeLight
                    }
                }

                Text {
                    anchors.horizontalCenter: page.horizontalCenter
                    y: page.height + (cell.chosen ? Look.thumbnailFrameFoot / 2 : 9) - height / 2
                    text: cell.index + 1
                    font.pixelSize: Look.thumbnailNumberSize
                    font.weight: cell.chosen ? Font.DemiBold : Font.Normal
                    color: cell.chosen ? "white" : Tokens.colors.labelsSecondary
                }

                ActionArea {
                    label: qsTr("Page %1").arg(cell.index + 1)
                    onClicked: sidebar.navigation.goToPage(cell.index)
                }
            }
        }

        // ---- Table of Contents ---------------------------------------------------
        TreeView {
            id: contents

            visible: sidebar.mode === "contents"
            anchors.fill: parent
            anchors.topMargin: 6
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: PdfBookmarkModel {
                document: sidebar.document
            }
            T.ScrollBar.vertical: ScrollBar {}

            delegate: Item {
                id: entry

                required property TreeView treeView
                required property bool isTreeNode
                required property bool expanded
                required property bool hasChildren
                required property int depth
                required property int row
                required property string title
                required property int page

                implicitWidth: contents.width
                implicitHeight: 28

                Rectangle {
                    anchors.fill: parent
                    radius: 8
                    color: Tokens.colors.accent
                    visible: entry.page === sidebar.navigation.currentPage
                    opacity: 0.18
                }
                Text {
                    visible: entry.hasChildren
                    x: 6 + entry.depth * 14
                    anchors.verticalCenter: parent.verticalCenter
                    text: entry.expanded ? "⌄" : "›"
                    font.pixelSize: WindowMetrics.body
                    color: Tokens.colors.labelsTertiary
                    ActionArea {
                        label: (entry.expanded ? qsTr("Collapse %1") : qsTr("Expand %1")).arg(entry.title)
                        onClicked: entry.treeView.toggleExpanded(entry.row)
                    }
                }
                Text {
                    x: 20 + entry.depth * 14
                    width: parent.width - x - 36
                    anchors.verticalCenter: parent.verticalCenter
                    text: entry.title
                    elide: Text.ElideRight
                    font.pixelSize: WindowMetrics.body
                    color: Tokens.colors.labelsPrimary
                }
                Text {
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: entry.page + 1
                    font.pixelSize: WindowMetrics.caption
                    color: Tokens.colors.labelsSecondary
                }
                ActionArea {
                    label: entry.title
                    anchors.leftMargin: 20 + entry.depth * 14
                    onClicked: sidebar.navigation.goToPage(entry.page)
                }
            }
        }
        Text {
            visible: sidebar.mode === "contents" && contents.rows === 0
            anchors.centerIn: parent
            text: "No Table of Contents"
            font.pixelSize: WindowMetrics.body
            color: Tokens.colors.labelsTertiary
        }

        // ---- Highlights and Notes -------------------------------------------------
        // Each highlight, underline, strike-through and note, page by page, as Preview lists
        // them: "Page 2" and who made it, over the text marked with a bar of its colour at
        // its left, or a note's words on its yellow; the one chosen on a grey card.
        ListView {
            id: highlights

            readonly property var marks: sidebar.markup.annotations
                .filter(a => Markup.isMarkup(a.kind) || a.kind === "note")
                .slice().sort((a, b) => a.page - b.page || a.y - b.y || a.x - b.x)

            visible: sidebar.mode === "highlights"
            anchors.fill: parent
            anchors.topMargin: 6
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            clip: true
            spacing: 4
            boundsBehavior: Flickable.StopAtBounds
            model: marks
            T.ScrollBar.vertical: ScrollBar {}

            delegate: Item {
                id: mark
                required property var modelData
                readonly property bool chosen: modelData.id === sidebar.markup.selectedId
                readonly property bool note: modelData.kind === "note"
                width: highlights.width
                height: body.height + 12

                Rectangle {
                    anchors.fill: parent
                    radius: 8
                    color: Qt.rgba(Tokens.colors.controlFill.r, Tokens.colors.controlFill.g, Tokens.colors.controlFill.b, 0.1)
                    visible: mark.chosen
                }
                Column {
                    id: body
                    x: 6
                    y: 6
                    width: parent.width - 12
                    spacing: 3
                    Item {
                        width: parent.width
                        height: 13
                        Text {
                            text: "Page " + (mark.modelData.page + 1)
                            font.pixelSize: Tokens.caption1Regular.pixelSize
                            font.weight: Font.DemiBold
                            color: Tokens.colors.labelsSecondary
                        }
                        Text {
                            anchors.right: parent.right
                            text: mark.modelData.author || ""
                            font.pixelSize: Tokens.caption1Regular.pixelSize
                            color: Tokens.colors.labelsTertiary
                        }
                    }
                    Rectangle {
                        visible: mark.note
                        width: parent.width
                        height: noteWords.implicitHeight + 12
                        radius: 3
                        color: "#fce868"
                        Text {
                            id: noteWords
                            x: 6
                            y: 6
                            width: parent.width - 12
                            wrapMode: Text.Wrap
                            maximumLineCount: 4
                            elide: Text.ElideRight
                            text: mark.modelData.text || " "
                            font.pixelSize: Tokens.caption1Regular.pixelSize
                            color: "#1d1d1f"
                        }
                    }
                    Item {
                        visible: !mark.note
                        width: parent.width
                        height: excerpt.implicitHeight
                        Rectangle {
                            width: 2
                            height: parent.height
                            color: mark.modelData.color || "#f8d06a"
                        }
                        Text {
                            id: excerpt
                            x: 6
                            width: parent.width - 6
                            wrapMode: Text.Wrap
                            maximumLineCount: 3
                            elide: Text.ElideRight
                            text: mark.modelData.text || Markup.kindName(mark.modelData.kind)
                            font.pixelSize: Tokens.caption1Regular.pixelSize
                            font.strikeout: mark.modelData.kind === "strikeout"
                            font.underline: mark.modelData.kind === "underline"
                            color: Tokens.colors.labelsPrimary
                        }
                    }
                }
                ActionArea {
                    label: qsTr("Page %1, %2").arg(mark.modelData.page + 1).arg(mark.modelData.text || Markup.kindName(mark.modelData.kind))
                    onClicked: {
                        sidebar.navigation.goToPage(mark.modelData.page);
                        sidebar.markup.selectedId = mark.modelData.id;
                    }
                }
            }
        }
        Text {
            visible: sidebar.mode === "highlights" && highlights.count === 0
            anchors.centerIn: parent
            width: parent.width - 40
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: "No Highlights or Notes"
            font.pixelSize: WindowMetrics.body
            color: Tokens.colors.labelsTertiary
        }

        // ---- Bookmarks -------------------------------------------------------------
        ListView {
            id: bookmarks

            visible: sidebar.mode === "bookmarks"
            anchors.fill: parent
            anchors.topMargin: 6
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            clip: true
            model: sidebar.navigation.bookmarks
            delegate: Item {
                id: mark
                required property int modelData
                width: bookmarks.width
                height: 28
                Rectangle {
                    anchors.fill: parent
                    radius: 8
                    color: Tokens.colors.accent
                    visible: mark.modelData === sidebar.navigation.currentPage
                    opacity: 0.18
                }
                Text {
                    x: 12
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Page " + (mark.modelData + 1)
                    font.pixelSize: WindowMetrics.body
                    color: Tokens.colors.labelsPrimary
                }
                ActionArea {
                    label: qsTr("Bookmark, page %1").arg(mark.modelData + 1)
                    onClicked: sidebar.navigation.goToPage(mark.modelData)
                }
            }
        }
        Text {
            visible: sidebar.mode === "bookmarks" && sidebar.navigation.bookmarks.length === 0
            anchors.centerIn: parent
            width: parent.width - 40
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: "No Bookmarks\nGo ▸ Add Bookmark (⌃D) marks the page shown."
            font.pixelSize: WindowMetrics.body
            lineHeight: 1.2
            color: Tokens.colors.labelsTertiary
        }

        // ---- What a search found ----------------------------------------------------
        Text {
            id: found
            Accessible.role: Accessible.StaticText
            Accessible.name: text
            Accessible.ignored: !visible
            visible: sidebar.mode === "search"
            x: 16
            y: 4
            text: !sidebar.searchModel ? "" : sidebar.searchModel.found === 1
                  ? qsTr("1 match") : qsTr("%1 matches").arg(sidebar.searchModel.found)
            font.pixelSize: WindowMetrics.caption
            font.weight: Font.DemiBold
            color: Tokens.colors.labelsSecondary
        }
        ListView {
            id: results

            visible: sidebar.mode === "search"
            anchors.fill: parent
            anchors.topMargin: 24
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: sidebar.searchModel.pages
            currentIndex: sidebar.searchModel ? sidebar.searchModel.activePageIndex : -1
            onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)
            T.ScrollBar.vertical: ScrollBar {}

            delegate: Item {
                id: hit
                required property int index
                required property var modelData
                readonly property int page: modelData.page
                readonly property string contextBefore: modelData.before
                readonly property string contextAfter: modelData.after
                readonly property bool chosen: index === results.currentIndex

                width: results.width
                height: 76
                Rectangle {
                    anchors.fill: parent
                    radius: 8
                    color: hit.chosen ? Tokens.colors.selectedBackground : "transparent"
                }
                PdfPageImage {
                    x: 8
                    anchors.verticalCenter: parent.verticalCenter
                    document: sidebar.document
                    currentFrame: hit.page
                    width: 34
                    height: 50
                    asynchronous: true
                    sourceSize.width: width * Screen.devicePixelRatio
                    fillMode: Image.PreserveAspectFit
                }
                Text {
                    x: 50
                    y: 7
                    width: parent.width - x - 8
                    elide: Text.ElideRight
                    text: qsTr("Page %1").arg(hit.page + 1) + "   " + (hit.modelData.count === 1
                          ? qsTr("1 match") : qsTr("%1 matches").arg(hit.modelData.count))
                    font: Tokens.caption1Regular
                    color: hit.chosen ? "white" : Tokens.colors.labelsSecondary
                }
                Text {
                    x: 50
                    y: 24
                    width: parent.width - x - 8
                    height: parent.height - y - 4
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    maximumLineCount: 3
                    wrapMode: Text.Wrap
                    font: Tokens.calloutRegular
                    color: hit.chosen ? "white" : Tokens.colors.labelsPrimary
                    text: (hit.contextBefore + sidebar.navigation.searchText + hit.contextAfter).replace(/[\s\u23ce]+/g, " ")
                }
                ActionArea {
                    label: qsTr("Page %1, %2").arg(hit.page + 1).arg(hit.contextBefore + sidebar.navigation.searchText + hit.contextAfter)
                    onClicked: {
                        sidebar.searchModel.currentResult = hit.modelData.row;
                        sidebar.navigation.goToPage(hit.page);
                    }
                }
            }
        }
    }
}
