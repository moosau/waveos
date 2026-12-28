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

    required property PreviewNavigation navigation
    required property MarkupController markup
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
    readonly property bool pdf: navigation.isPdf

    // Room for the title: when the window is too narrow for everything, the search field
    // becomes its button first, then the highlighter's group goes into the overflow.
    readonly property real titleWanted: Math.min(280, title.implicitWidth)
    readonly property real fixedWidth: zoomItem.width + Look.groupGaps[1]
                                       + editGroup.width + Look.groupGaps[2] + markupButton.width + Look.groupGaps[3]
                                       + shareGroup.width + (bar.pdf ? Look.groupGaps[4] : 0) + Look.toolbarEnd + 12
    readonly property real highlightRoom: highlightItem.implicitWidth + Look.groupGaps[0]
    readonly property real overflowRoom: overflowButton.implicitWidth + Look.groupGaps[4]
    readonly property real titleStart: bar.pdf ? (bar.navigation.sidebarShown ? bar.contentX + Look.titleGap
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
        x: bar.navigation.sidebarShown ? bar.contentX - Look.sidebarButtonEnd - width : Look.sidebarButtonX
        y: Look.controlsCentre - height / 2
        width: Look.sidebarButtonWidth
        height: Look.sidebarButtonHeight
        color: "transparent"
        SidebarToggle {
            width: parent.width - 18
            height: parent.height
            style: GlassButton.Flat
            shown: bar.navigation.sidebarShown
            shortcutText: "⌃⌥1"
            onToggleRequested: bar.navigation.toggleSidebar()
        }
        GlassButton {
            anchors.right: parent.right
            width: 18
            height: parent.height
            style: GlassButton.Flat
            glyph: "chevronDown"
            glyphSize: 11
            Accessible.name: "Sidebar Options"
            onClicked: sidebarMenu.popupUnder(sidebarButton, -4, sidebarButton.height + 4)
        }

        PreviewMenu {
            id: sidebarMenu
            MenuItem { text: bar.navigation.sidebarShown ? "Hide Sidebar" : "Show Sidebar"; onTriggered: bar.navigation.toggleSidebar() }
            MenuItem { text: "Thumbnails"; checkable: true; checked: bar.navigation.sidebarShown && bar.navigation.sidebarMode === "thumbnails"; onTriggered: bar.navigation.showSidebarMode("thumbnails") }
            MenuItem { text: "Table of Contents"; checkable: true; checked: bar.navigation.sidebarShown && bar.navigation.sidebarMode === "contents"; onTriggered: bar.navigation.showSidebarMode("contents") }
            MenuItem { text: "Highlights and Notes"; checkable: true; checked: bar.navigation.sidebarShown && bar.navigation.sidebarMode === "highlights"; onTriggered: bar.navigation.showSidebarMode("highlights") }
            MenuItem { text: "Bookmarks"; checkable: true; checked: bar.navigation.sidebarShown && bar.navigation.sidebarMode === "bookmarks"; onTriggered: bar.navigation.showSidebarMode("bookmarks") }
            MenuItem { text: "Contact Sheet"; checkable: true; checked: bar.navigation.contactSheet; onTriggered: bar.navigation.contactSheet = !bar.navigation.contactSheet }
            MenuSeparator {}
            MenuItem { text: "Continuous Scroll"; checkable: true; checked: bar.navigation.displayMode === 0; onTriggered: bar.navigation.displayMode = 0 }
            MenuItem { text: "Single Page"; checkable: true; checked: bar.navigation.displayMode === 1; onTriggered: bar.navigation.displayMode = 1 }
            MenuItem { text: "Two Pages"; checkable: true; checked: bar.navigation.displayMode === 2; onTriggered: bar.navigation.displayMode = 2 }
        }
    }

    WindowTitle {
        id: title

        x: bar.pdf ? (bar.navigation.sidebarShown ? bar.contentX + Look.titleGap : sidebarButton.x + sidebarButton.width + Look.titleAfterButton)
                   : Look.imageTitleX
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(0, trailing.x - x - 12)
        clip: true
        text: bar.navigation.fileName
        // "— Edited" after a change not yet saved.
        subtitle: {
            const page = bar.pdf && bar.navigation.pageCount > 0 ? "Page " + (bar.navigation.currentPage + 1) + " of " + bar.navigation.pageCount : "";
            return bar.markup.edited ? (page !== "" ? page + " — Edited" : "Edited") : page;
        }
    }

    // ---- the groups at the end -----------------------------------------------------

    component ColourItem: MenuItem {
        required property var colour
        text: colour.name
        enabled: bar.pdf
        checkable: true
        checked: bar.markup.highlightKind === "highlight" && bar.markup.highlightColour === colour.value
        onTriggered: bar.markup.setHighlightStyle("highlight", colour.value)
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
            checked: bar.markup.highlighting
            onTriggered: bar.markup.toggleHighlighter()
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
            checked: bar.markup.highlightKind === "underline"
            onTriggered: bar.markup.setHighlightStyle("underline")
        }
        MenuItem {
            text: "Strikethrough"
            enabled: bar.pdf
            checkable: true
            checked: bar.markup.highlightKind === "strikeout"
            onTriggered: bar.markup.setHighlightStyle("strikeout")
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
                    Accessible.name: qsTr("Zoom Out")
                    id: zoomOut
                    controlSize: Look.toolbarSize
                    icon.source: Look.sym("zoom-out")
                    enabled: bar.navigation.canZoomOut
                    onClicked: bar.navigation.zoomOut()
                }
                ToolbarButton {
                    Accessible.name: qsTr("Actual Size")
                    id: zoomActual
                    controlSize: Look.toolbarSize
                    icon.source: Look.sym("zoom-actual")
                    onClicked: bar.navigation.actualSize()
                }
                ToolbarButton {
                    Accessible.name: qsTr("Zoom In")
                    controlSize: Look.toolbarSize
                    icon.source: Look.sym("zoom-in")
                    enabled: bar.navigation.canZoomIn
                    onClicked: bar.navigation.zoomIn()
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
                    Accessible.name: qsTr("Highlight")
                    id: highlighter
                    controlSize: Look.toolbarSize
                    icon.source: Look.sym("highlighter")
                    enabled: bar.pdf
                    checkable: true
                    checked: bar.markup.highlighting
                    onClicked: bar.markup.toggleHighlighter()
                }
                ToolbarButton {
                    Accessible.name: qsTr("Highlight Options")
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
                Accessible.name: qsTr("Crop")
                controlSize: Look.toolbarSize
                width: Look.editButtonWidth
                icon.source: Look.sym("crop")
                // Only with a part of the picture chosen.
                enabled: !bar.pdf && bar.markup.area !== null
                onClicked: bar.markup.cropToArea()
            }
            ToolbarButton {
                Accessible.name: qsTr("Rotate Left")
                controlSize: Look.toolbarSize
                width: Look.editButtonWidth
                icon.source: Look.sym("rotate-left")
                onClicked: bar.navigation.rotate(-90)
            }
            // Fill & Sign: the markup toolbar, with the signatures open.
            ToolbarButton {
                Accessible.name: qsTr("Fill and Sign")
                controlSize: Look.toolbarSize
                width: Look.editButtonWidth
                icon.source: Look.sym("form")
                onClicked: bar.markup.fillAndSign()
            }
        }

        Item { width: Look.groupGaps[2]; height: 1 }

        // Markup: the markup toolbar shown or hidden; while it is shown, the button is a disc
        // of the accent colour with its symbol white, as a toolbar button that is on is drawn.
        ToolbarButton {
            Accessible.name: qsTr("Markup")
            id: markupButton
            controlSize: Look.toolbarSize
            icon.source: Look.sym("markup")
            onClicked: bar.markup.toggleMarkup()

            Rectangle {
                visible: bar.markup.markupShown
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
                Accessible.name: qsTr("Inspector")
                controlSize: Look.toolbarSize
                icon.source: Look.sym("info")
                checkable: true
                checked: bar.navigation.inspectorShown
                onClicked: bar.navigation.inspectorShown = !bar.navigation.inspectorShown
            }
            ToolbarButton {
                Accessible.name: qsTr("Share")
                id: shareButton
                controlSize: Look.toolbarSize
                icon.source: Look.sym("share")
                onClicked: shareMenu.popupUnder(shareButton, 0, shareButton.height + 6)

                PreviewMenu {
                    id: shareMenu
                    MenuItem { text: "Copy"; onTriggered: preview.copyFile(bar.navigation.fileUrl) }
                    MenuItem { text: "Show in Files"; onTriggered: preview.showInFiles(bar.navigation.fileUrl) }
                    MenuSeparator {}
                    MenuItem { text: "Open With Other Application…"; onTriggered: preview.openWithOther(bar.navigation.fileUrl) }
                    MenuItem { text: "Print…"; onTriggered: preview.print(bar.navigation.fileUrl) }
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
            onTextChanged: bar.navigation.searchText = text
            onAccepted: bar.navigation.nextResult()
            onActiveFocusChanged: if (!activeFocus && text === "") bar.searchOpen = false
            // As macOS: Escape empties the field first (the document's matches stay); a
            // press on the empty field closes the search and gives the pages the keys.
            Keys.onEscapePressed: {
                if (search.text.length > 0) {
                    search.clear();
                } else {
                    bar.searchOpen = false;
                    bar.navigation.forceActiveFocusOnPages();
                }
            }
            Connections {
                target: bar.navigation
                function onSearchTextChanged() {
                    if (bar.navigation.searchText !== search.text)
                        search.text = bar.navigation.searchText;
                }
            }
        }

        ToolbarButton {
            Accessible.name: qsTr("Find in Document")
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
            Accessible.name: qsTr("More Tools")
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