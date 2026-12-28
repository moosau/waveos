import QtQuick.Templates as T
import QtQuick
import WaveOS.Design as D
import WaveOSShell

Item {
    id: surface
    required property var host
    required property var catalogue
    signal restoreFocus()

    function revealIndex(marked) {
        for (const view of [results, browseList, browseGrid, copyList]) {
            if (view.visible && marked < view.count) {
                view.positionViewAtIndex(marked, view === browseGrid ? GridView.Contain : ListView.Contain);
            }
        }
        if (surface.host.fileGrid) {
            fileView.reach(marked);
        }
    }

    // A thin line across a panel, stopping short of its sides.
    component Hairline: Rectangle {
        x: Look.searchInset
        width: parent.width - 2 * Look.searchInset
        height: 1
        color: Look.searchHairline
    }
    // The line under the field.
    Hairline {
        visible: surface.host.bodyHeight > 0
        y: Look.searchHeadHeight
    }

    // The chips of what a search of everything found, or of Files' kinds.
    SearchChips {
        onRestoreFocus: surface.restoreFocus()
        id: foundChips
        visible: !surface.host.apps && (surface.host.mode === "files" || (surface.host.mode.length === 0 && surface.host.searching)) && count > 0
        x: Look.searchInset
        y: Look.searchHeadHeight + (Look.searchChipsHeight - Look.searchKindHeight) / 2
        width: parent.width - 2 * Look.searchInset
        model: surface.host.chips
        chosen: surface.host.chosenChip
        fill: surface.host.mode === "files" && !surface.host.searching && count >= 4
        onChoose: name => surface.host.category = name
    }

    // What a search found, or in the Applications view what the words mean.
    ListView {
        id: results
        readonly property real startY: surface.host.apps ? Look.searchHeadHeight + 1 + Look.searchListPadding : Look.searchHeadHeight + surface.host.hitsTop
        visible: (surface.host.searching && (surface.host.apps || surface.host.mode.length === 0)) || (!surface.host.apps && surface.host.mode === "actions")
        y: startY
        width: parent.width
        height: Math.max(0, surface.height - startY - (surface.host.apps ? Look.searchListPadding : 0))
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: visible ? surface.host.found : []
        T.ScrollBar.vertical: D.ScrollBar { windowActive: true }

        delegate: SearchResultRow {
            host: surface.host
            marked: index === surface.host.marked
        }
    }

    // Files: its kinds above a line, and the grid of files under it.
    Hairline {
        visible: surface.host.fileGrid
        y: Look.searchHeadHeight + Look.searchChipsHeight
    }
    Flickable {
        id: fileView
        readonly property real startY: Look.searchHeadHeight + Look.searchChipsHeight + 1
        readonly property int columns: Look.searchFileColumns
        readonly property int split: surface.host.searching ? 0 : surface.host.fileSuggestions.length
        readonly property real recentsTop: split > 0 ? Look.searchSectionHeight : 0
        // Where the cell at that place in what is listed lies, from the top.
        function cellY(place) {
            if (surface.host.searching) {
                return Math.floor(place / columns) * Look.searchFileCellHeight;
            }
            if (place < split) {
                return Look.searchSectionCellsTop;
            }
            return recentsTop + Look.searchSectionCellsTop + Math.floor((place - split) / columns) * Look.searchFileCellHeight;
        }
        // Scrolls so that the cell is in sight.
        function reach(place) {
            if (place < 0 || place >= surface.host.found.length) {
                return;
            }
            const y = cellY(place);
            if (y < contentY) {
                contentY = Math.max(0, y - (place < split || surface.host.searching ? cellY(0) : Look.searchSectionCellsTop));
            } else if (y + Look.searchFileCellHeight > contentY + height) {
                contentY = Math.min(contentHeight - height, y + Look.searchFileCellHeight - height + Look.searchListPadding);
            }
        }

        visible: surface.host.fileGrid
        y: startY
        width: parent.width
        height: Math.max(0, surface.height - startY)
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        contentWidth: width
        contentHeight: surface.host.searching
            ? Math.ceil(surface.host.found.length / columns) * Look.searchFileCellHeight + Look.searchListPadding
            : recentsTop + (surface.host.fileRecents.length > 0 ? Look.searchSectionCellsTop + Math.ceil(surface.host.fileRecents.length / columns) * Look.searchFileCellHeight + Look.searchListPadding : 0)
        T.ScrollBar.vertical: D.ScrollBar { windowActive: true }

        // With words: the files they name.
        Grid {
            visible: surface.host.searching
            x: (fileView.width - fileView.columns * Look.searchFileCellWidth) / 2
            columns: fileView.columns
            Repeater {
                model: surface.host.fileGrid && surface.host.searching ? surface.host.found : []
                SearchFileCell {
                    host: surface.host
                    required property int index
                    required property var modelData
                    place: index
                    file: modelData
                    marked: index === surface.host.marked && (surface.host.autoMark || surface.host.picked)
                }
            }
        }

        // Without: Suggestions, and Recents under it.
        Item {
            visible: !surface.host.searching && fileView.split > 0
            width: fileView.width
            height: Look.searchSectionHeight

            Text {
                x: Look.searchInset
                y: Look.searchSectionBaseline - baselineOffset
                text: "Suggestions"
                color: D.Tokens.colors.labelsVibrantPrimaryAlpha
                font.pixelSize: Look.searchSectionTitleSize
                font.weight: Font.Bold
            }
            Row {
                x: (fileView.width - fileView.columns * Look.searchFileCellWidth) / 2
                y: Look.searchSectionCellsTop
                Repeater {
                    model: surface.host.fileGrid && !surface.host.searching ? surface.host.fileSuggestions : []
                    SearchFileCell {
                        host: surface.host
                        required property int index
                        required property var modelData
                        place: index
                        file: modelData
                        marked: index === surface.host.marked && surface.host.picked
                    }
                }
            }
            Hairline {
                y: Look.searchSectionHeight - 1
            }
        }
        Item {
            visible: !surface.host.searching && surface.host.fileRecents.length > 0
            y: fileView.recentsTop
            width: fileView.width

            Text {
                x: Look.searchInset
                y: Look.searchSectionBaseline - baselineOffset
                text: "Recents"
                color: D.Tokens.colors.labelsVibrantPrimaryAlpha
                font.pixelSize: Look.searchSectionTitleSize
                font.weight: Font.Bold
            }
            Grid {
                x: (fileView.width - fileView.columns * Look.searchFileCellWidth) / 2
                y: Look.searchSectionCellsTop
                columns: fileView.columns
                Repeater {
                    model: surface.host.fileGrid && !surface.host.searching ? surface.host.fileRecents : []
                    SearchFileCell {
                        host: surface.host
                        required property int index
                        required property var modelData
                        place: fileView.split + index
                        file: modelData
                        marked: fileView.split + index === surface.host.marked && surface.host.picked
                    }
                }
            }
        }
    }

    // Clipboard: what was copied, newest first.
    ListView {
        id: copyList
        visible: !surface.host.apps && surface.host.mode === "clipboard"
        y: Look.searchHeadHeight + 1 + Look.searchListPadding
        width: parent.width
        height: Math.max(0, surface.height - y - Look.searchListPadding)
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: visible ? surface.host.found : []
        T.ScrollBar.vertical: D.ScrollBar { windowActive: true }

        delegate: SearchCopyRow {
            host: surface.host
            marked: index === surface.host.marked && surface.host.picked
        }
    }

    // Nothing to list in Files or Clipboard.
    Text {
        visible: !surface.host.apps && surface.host.found.length === 0
            && (surface.host.mode === "clipboard" || surface.host.mode === "actions" || (surface.host.mode === "files" && (surface.host.searching ? !files.busy : true)))
        anchors.horizontalCenter: parent.horizontalCenter
        y: (surface.host.mode === "files" ? fileView.startY : Look.searchHeadHeight) + Look.searchEmptyHeight / 2 - height / 2
        text: surface.host.mode === "actions" ? "No Actions" : surface.host.mode === "clipboard" ? (clipboard.available || surface.host.searching ? "No Items" : "The clipboard is not being kept")
            : surface.host.searching ? "No Results" : "No Recent Files"
        color: D.Tokens.colors.labelsVibrantPrimaryAlpha
        font.pixelSize: Look.searchEmptyTextSize
    }

    // The kinds of app, to narrow the Applications view to one of them.
    SearchChips {
        onRestoreFocus: surface.restoreFocus()
        id: kinds
        visible: surface.host.browsing
        x: Look.searchInset
        y: Look.searchHeadHeight + 1 + (Look.searchKindsHeight - Look.searchKindHeight) / 2
        width: parent.width - 2 * Look.searchInset
        model: surface.catalogue.kinds
        chosen: surface.host.kind
        // Spread across the whole row, as the design's are (804 across).
        fill: true
        onChoose: name => surface.host.kind = name
    }

    Hairline {
        visible: surface.host.browsing
        y: Look.searchHeadHeight + 1 + Look.searchKindsHeight
    }

    // The row of the apps used last, over every app; not while narrowed.
    Component {
        id: suggestedRow
        Item {
            readonly property bool shown: surface.host.kind.length === 0
            width: browseList.width
            height: shown ? Look.searchSuggestedHeight + 1 + (surface.host.asGrid ? Look.searchGridTop : 0) : 0
            visible: shown

            Repeater {
                model: surface.catalogue.suggested
                SearchAppCell {
                    host: surface.host
                    x: Look.searchGridInset + index * Look.searchCellWidth
                }
            }
            Hairline {
                y: Look.searchSuggestedHeight
            }
        }
    }

    // Every app, as a list.
    ListView {
        id: browseList
        visible: surface.host.browsing && !surface.host.asGrid
        y: Look.searchHeadHeight + 2 + Look.searchKindsHeight
        width: parent.width
        height: Math.max(0, surface.host.bodyHeight - 2 - Look.searchKindsHeight)
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: visible ? surface.host.found : []
        header: suggestedRow
        T.ScrollBar.vertical: D.ScrollBar { windowActive: true }

        delegate: SearchAppRow {
            host: surface.host
            marked: index === surface.host.marked && surface.host.picked
        }
    }

    // Every app, as icons.
    GridView {
        id: browseGrid
        visible: surface.host.asGrid
        y: browseList.y
        width: parent.width
        height: browseList.height
        leftMargin: Look.searchGridInset
        rightMargin: Look.searchGridInset
        cellWidth: Look.searchCellWidth
        cellHeight: Look.searchCellHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: visible ? surface.host.found : []
        header: Item {
            // The suggested row is laid from the panel's edge, as the list's.
            width: browseGrid.width - 2 * Look.searchGridInset
            height: suggestedLoader.height
            Loader {
                id: suggestedLoader
                x: -Look.searchGridInset
                sourceComponent: suggestedRow
            }
        }
        T.ScrollBar.vertical: D.ScrollBar { windowActive: true }

        delegate: SearchAppCell {
            host: surface.host
            marked: index === surface.host.marked && surface.host.picked
            onPointedAt: where => surface.host.pointed(index, where)
        }
    }
}
