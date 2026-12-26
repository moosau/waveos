pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design
import WaveOSPreview
import "markup.js" as Markup

// Preview's toolbar: the sidebar button (a symbol and a chevron, its menu the sidebar's
// views and how the pages are laid out) and the document's name, with
// "Page 1 of 29" under it; at the end, each on its capsule of glass, Zoom Out, Actual Size
// and Zoom In; the highlighter and its chevron; Crop, Rotate and Fill & Sign; Markup;
// Get Info and Share; and the search field, or a button for it where it has no room. A picture has no sidebar or search. Where the
// window is too narrow for the highlighter, it goes into the » menu at the toolbar's end,
// as items move into the toolbar's overflow. The room between moves the window, and
// a double click zooms it.
Item {
    id: bar

    required property var host
    // Where the window's content starts (the sidebar's glass's right edge, or 0).
    property real contentX: 0

    function focusSearch() {
        searchOpen = true;
        Qt.callLater(() => {
            search.forceActiveFocus();
            search.selectAll();
        });
    }
    // The search field opened from its button, where the window has no room for it always.
    property bool searchOpen: false

    readonly property color symbolColor: Tokens.colors.labelsVibrantPrimaryAlpha
    readonly property bool pdf: host.isPdf

    // Room for the title: when the window is too narrow for everything, the search field
    // becomes its button first, then the highlighter's group goes into the overflow.
    readonly property real titleWanted: Math.min(280, title.implicitWidth)
    readonly property real fixedWidth: zoomItem.width + Look.groupGaps[1]
                                       + editGroup.width + Look.groupGaps[2] + markupButton.width + Look.groupGaps[3]
                                       + shareGroup.width + (bar.pdf ? Look.groupGaps[4] : 0) + Look.toolbarEnd + 12
    readonly property real highlightRoom: highlightItem.implicitWidth + Look.groupGaps[0]
    readonly property real overflowRoom: overflowButton.implicitWidth + Look.groupGaps[4]
    readonly property real titleStart: bar.pdf ? (bar.host.sidebarShown ? bar.contentX + Look.titleGap
                                                  : Look.sidebarButtonX + Look.sidebarButtonWidth + Look.titleAfterButton)
                                               : Look.imageTitleX
    readonly property real spare: bar.width - titleStart - titleWanted - fixedWidth
    readonly property bool showsField: bar.pdf && (searchOpen || search.text !== "" || spare >= Look.searchFieldWidth + highlightRoom)
    readonly property bool compact: spare < (showsField ? Look.searchFieldMinimumWidth : bar.pdf ? searchButton.width : 0) + highlightRoom
    readonly property real searchWidth: Math.max(Look.searchFieldMinimumWidth,
        Math.min(Look.searchFieldWidth, spare - (compact ? overflowRoom : highlightRoom)))

    height: Look.toolbarHeight

    WindowMover {
        anchors.fill: parent
    }

    // ---- the sidebar button and the title ------------------------------------------

    Rectangle {
        id: sidebarButton

        visible: bar.pdf
        x: bar.host.sidebarShown ? bar.contentX - Look.sidebarButtonEnd - width : Look.sidebarButtonX
        y: Look.controlsCentre - height / 2
        width: Look.sidebarButtonWidth
        height: Look.sidebarButtonHeight
        radius: height / 2
        // A grey pill while pressed or while its menu is open, as the kit's toolbar
        // button without glass; nothing otherwise.
        readonly property bool lit: sidebarTap.pressed || sidebarMenu.visible
        color: lit ? Qt.rgba(Tokens.colors.controlFill.r, Tokens.colors.controlFill.g, Tokens.colors.controlFill.b, 0.1) : "transparent"

        SymbolIcon {
            x: 6
            anchors.verticalCenter: parent.verticalCenter
            size: 19.5
            source: Look.sym("sidebar")
            color: bar.symbolColor
        }
        SymbolIcon {
            x: parent.width - width - 7
            anchors.verticalCenter: parent.verticalCenter
            size: 11
            source: Look.sym("chevron-down")
            color: bar.symbolColor
        }
        MouseArea {
            id: sidebarTap
            anchors.fill: parent
            onClicked: sidebarMenu.popupUnder(sidebarButton, -4, sidebarButton.height + 4)
        }

        PreviewMenu {
            id: sidebarMenu
            MenuItem { text: bar.host.sidebarShown ? "Hide Sidebar" : "Show Sidebar"; onTriggered: bar.host.toggleSidebar() }
            MenuItem { text: "Thumbnails"; checkable: true; checked: bar.host.sidebarShown && bar.host.sidebarMode === "thumbnails"; onTriggered: bar.host.showSidebarMode("thumbnails") }
            MenuItem { text: "Table of Contents"; checkable: true; checked: bar.host.sidebarShown && bar.host.sidebarMode === "contents"; onTriggered: bar.host.showSidebarMode("contents") }
            MenuItem { text: "Highlights and Notes"; checkable: true; checked: bar.host.sidebarShown && bar.host.sidebarMode === "highlights"; onTriggered: bar.host.showSidebarMode("highlights") }
            MenuItem { text: "Bookmarks"; checkable: true; checked: bar.host.sidebarShown && bar.host.sidebarMode === "bookmarks"; onTriggered: bar.host.showSidebarMode("bookmarks") }
            MenuItem { text: "Contact Sheet"; checkable: true; checked: bar.host.contactSheet; onTriggered: bar.host.contactSheet = !bar.host.contactSheet }
            MenuSeparator {}
            MenuItem { text: "Continuous Scroll"; checkable: true; checked: bar.host.displayMode === 0; onTriggered: bar.host.displayMode = 0 }
            MenuItem { text: "Single Page"; checkable: true; checked: bar.host.displayMode === 1; onTriggered: bar.host.displayMode = 1 }
            MenuItem { text: "Two Pages"; checkable: true; checked: bar.host.displayMode === 2; onTriggered: bar.host.displayMode = 2 }
        }
    }

    WindowTitle {
        id: title

        x: bar.pdf ? (bar.host.sidebarShown ? bar.contentX + Look.titleGap : sidebarButton.x + sidebarButton.width + Look.titleAfterButton)
                   : Look.imageTitleX
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(0, trailing.x - x - 12)
        clip: true
        text: bar.host.fileName
        // "— Edited" after a change not yet saved.
        subtitle: {
            const page = bar.pdf && bar.host.pageCount > 0 ? "Page " + (bar.host.currentPage + 1) + " of " + bar.host.pageCount : "";
            return bar.host.edited ? (page !== "" ? page + " — Edited" : "Edited") : page;
        }
    }

    // ---- the groups at the end -----------------------------------------------------

    component ColourItem: MenuItem {
        required property var colour
        text: colour.name
        enabled: bar.pdf
        checkable: true
        checked: bar.host.highlightKind === "highlight" && bar.host.highlightColour === colour.value
        onTriggered: bar.host.setHighlightStyle("highlight", colour.value)
    }

    // The highlighter's menu: its colours, and Underline and Strikethrough, the one in use
    // ticked; in the overflow, Highlight first.
    component HighlightMenu: PreviewMenu {
        id: menu
        property bool showsHighlight: false
        MenuItem {
            visible: menu.showsHighlight
            height: visible ? implicitHeight : 0
            text: "Highlight"
            enabled: bar.pdf
            checkable: true
            checked: bar.host.highlighting
            onTriggered: bar.host.toggleHighlighter()
        }
        ColourItem { colour: Markup.highlightColours[0] }
        ColourItem { colour: Markup.highlightColours[1] }
        ColourItem { colour: Markup.highlightColours[2] }
        ColourItem { colour: Markup.highlightColours[3] }
        ColourItem { colour: Markup.highlightColours[4] }
        MenuSeparator {}
        MenuItem {
            text: "Underline"
            enabled: bar.pdf
            checkable: true
            checked: bar.host.highlightKind === "underline"
            onTriggered: bar.host.setHighlightStyle("underline")
        }
        MenuItem {
            text: "Strikethrough"
            enabled: bar.pdf
            checkable: true
            checked: bar.host.highlightKind === "strikeout"
            onTriggered: bar.host.setHighlightStyle("strikeout")
        }
    }

    // A hairline between two buttons on one capsule, as Preview draws them.
    component Hairline: Rectangle {
        required property Item after
        x: after.parent.x + after.x + after.width
        anchors.verticalCenter: parent.verticalCenter
        width: 1
        height: 18
        color: Tokens.colors.labelsQuaternary
    }

    Row {
        id: trailing

        anchors.right: parent.right
        anchors.rightMargin: Look.toolbarEnd
        anchors.verticalCenter: parent.verticalCenter

        Item {
            id: zoomItem
            width: zoomGroup.width
            height: zoomGroup.height
            ToolbarGroup {
                id: zoomGroup
                controlSize: Look.toolbarSize
                ToolbarButton {
                    id: zoomOut
                    controlSize: Look.toolbarSize
                    icon.source: Look.sym("zoom-out")
                    enabled: bar.host.canZoomOut
                    onClicked: bar.host.zoomOut()
                }
                ToolbarButton {
                    id: zoomActual
                    controlSize: Look.toolbarSize
                    icon.source: Look.sym("zoom-actual")
                    onClicked: bar.host.actualSize()
                }
                ToolbarButton {
                    controlSize: Look.toolbarSize
                    icon.source: Look.sym("zoom-in")
                    enabled: bar.host.canZoomIn
                    onClicked: bar.host.zoomIn()
                }
            }
            Hairline { after: zoomOut }
            Hairline { after: zoomActual }
        }

        Item { width: Look.groupGaps[0]; height: 1; visible: !bar.compact }

        Item {
            id: highlightItem
            visible: !bar.compact
            implicitWidth: highlightGroup.width
            width: implicitWidth
            height: highlightGroup.height
            ToolbarGroup {
                id: highlightGroup
                controlSize: Look.toolbarSize
                // The highlighter: text chosen is highlighted at once; with none, it is
                // turned on for the text chosen next (a picture has no text to highlight).
                ToolbarButton {
                    id: highlighter
                    controlSize: Look.toolbarSize
                    icon.source: Look.sym("highlighter")
                    enabled: bar.pdf
                    checkable: true
                    checked: bar.host.highlighting
                    onClicked: bar.host.toggleHighlighter()
                }
                ToolbarButton {
                    id: highlightChevron
                    controlSize: Look.toolbarSize
                    width: 32
                    glyph: "chevronDown"
                    enabled: bar.pdf
                    onClicked: highlightMenu.popupUnder(highlightChevron, -8, highlightChevron.height + 6)

                    HighlightMenu {
                        id: highlightMenu
                    }
                }
            }
            Hairline { after: highlighter }
        }

        Item { width: Look.groupGaps[1]; height: 1 }

        ToolbarGroup {
            id: editGroup
            controlSize: Look.toolbarSize
            ToolbarButton {
                controlSize: Look.toolbarSize
                width: Look.editButtonWidth
                icon.source: Look.sym("crop")
                // Only with a part of the picture chosen.
                enabled: !bar.pdf && bar.host.area !== null
                onClicked: bar.host.cropToArea()
            }
            ToolbarButton {
                controlSize: Look.toolbarSize
                width: Look.editButtonWidth
                icon.source: Look.sym("rotate-left")
                onClicked: bar.host.rotate(-90)
            }
            // Fill & Sign: the markup toolbar, with the signatures open.
            ToolbarButton {
                controlSize: Look.toolbarSize
                width: Look.editButtonWidth
                icon.source: Look.sym("form")
                onClicked: bar.host.fillAndSign()
            }
        }

        Item { width: Look.groupGaps[2]; height: 1 }

        // Markup: the markup toolbar shown or hidden; while it is shown, the button is a disc
        // of the accent colour with its symbol white, as a toolbar button that is on is drawn.
        ToolbarButton {
            id: markupButton
            controlSize: Look.toolbarSize
            icon.source: Look.sym("markup")
            onClicked: bar.host.toggleMarkup()

            Rectangle {
                visible: bar.host.markupShown
                anchors.centerIn: parent
                width: parent.height - 4
                height: width
                radius: width / 2
                color: Tokens.colors.accent
                SymbolIcon {
                    anchors.centerIn: parent
                    size: markupButton.symbolSize
                    source: Look.sym("markup")
                    color: "white"
                }
            }
        }

        Item { width: Look.groupGaps[3]; height: 1 }

        ToolbarGroup {
            id: shareGroup
            controlSize: Look.toolbarSize
            ToolbarButton {
                controlSize: Look.toolbarSize
                icon.source: Look.sym("info")
                checkable: true
                checked: bar.host.inspectorShown
                onClicked: bar.host.inspectorShown = !bar.host.inspectorShown
            }
            ToolbarButton {
                id: shareButton
                controlSize: Look.toolbarSize
                icon.source: Look.sym("share")
                onClicked: shareMenu.popupUnder(shareButton, 0, shareButton.height + 6)

                PreviewMenu {
                    id: shareMenu
                    MenuItem { text: "Copy"; onTriggered: preview.copyFile(bar.host.fileUrl) }
                    MenuItem { text: "Show in Files"; onTriggered: preview.showInFiles(bar.host.fileUrl) }
                    MenuSeparator {}
                    MenuItem { text: "Open With Other Application…"; onTriggered: preview.openWithOther(bar.host.fileUrl) }
                    MenuItem { text: "Print…"; onTriggered: preview.print(bar.host.fileUrl) }
                }
            }
        }

        Item { width: Look.groupGaps[4]; height: 1; visible: bar.pdf }

        SearchField {
            id: search
            visible: bar.showsField
            anchors.verticalCenter: parent.verticalCenter
            width: bar.searchWidth
            toolbar: true
            controlSize: Look.toolbarSize
            placeholderText: "Search"
            onTextChanged: bar.host.searchText = text
            onAccepted: bar.host.nextResult()
            onActiveFocusChanged: if (!activeFocus && text === "") bar.searchOpen = false
            // As macOS: Escape empties the field first (the document's matches stay); a
            // press on the empty field closes the search and gives the pages the keys.
            Keys.onEscapePressed: {
                if (search.text.length > 0) {
                    search.clear();
                } else {
                    bar.searchOpen = false;
                    bar.host.forceActiveFocusOnPages();
                }
            }
            Connections {
                target: bar.host
                function onSearchTextChanged() {
                    if (bar.host.searchText !== search.text)
                        search.text = bar.host.searchText;
                }
            }
        }

        ToolbarButton {
            id: searchButton
            visible: bar.pdf && !bar.showsField
            controlSize: Look.toolbarSize
            width: height
            icon.source: Look.sym("magnifier")
            onClicked: bar.focusSearch()
        }

        // The overflow: what the window is too narrow for.
        Item { width: Look.groupGaps[4]; height: 1; visible: bar.compact }
        ToolbarButton {
            id: overflowButton
            visible: bar.compact
            controlSize: Look.toolbarSize
            icon.source: Look.sym("chevron-forward-2")
            // Its right edge under the button's.
            onClicked: overflowMenu.popupUnder(overflowButton, overflowButton.width - (overflowMenu.implicitWidth - overflowMenu.roomLeft - overflowMenu.roomRight), overflowButton.height + 6)

            HighlightMenu {
                id: overflowMenu
                showsHighlight: true
            }
        }
    }
}