pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSWeather

// Weather's sidebar, as WaveOS's: a pane of the sky darkened, inside the window's edge,
// with the traffic lights and the sidebar button along its top, the search field under
// them, and the places kept as cards of their own skies, My Location first. Typing in the
// field lists the cities of that name instead (Open-Meteo's search), the first one chosen;
// Return or a click shows the one chosen beside it, to be added with +.
Item {
    id: sidebar

    required property var host

    readonly property bool searching: search.text.trim() !== ""
    property var results: []
    property bool searchBusy: false
    property bool searchFailed: false
    property int resultIndex: 0

    signal placeChosen(string key)
    signal resultChosen(var result)
    signal searchCleared()

    function focusSearch() {
        search.forceActiveFocus();
        search.selectAll();
    }
    function clearSearch() {
        search.text = "";
        results = [];
    }

    // The pane: the sky behind, darkened, with a pale rim.
    Rectangle {
        id: pane
        x: Look.sidebarMargin
        y: Look.sidebarMargin
        width: parent.width - 2 * Look.sidebarMargin
        height: parent.height - 2 * Look.sidebarMargin
        radius: Look.sidebarRadius
        color: Look.sidebarTint
        border.width: 1
        border.color: Look.sidebarRim
    }

    WindowMover {
        x: pane.x
        y: pane.y
        width: pane.width
        height: Look.searchTop - Look.sidebarMargin - 4
    }
    WindowControls {
        x: Look.controlsX
        y: Look.controlsCentre - height / 2
        dark: true
    }
    // Hide the sidebar.
    T.AbstractButton {
        id: sidebarButton
        x: pane.x + pane.width - Look.sidebarButtonInset - width / 2
        y: Look.controlsCentre - height / 2
        width: 32
        height: 28
        focusPolicy: Qt.NoFocus
        onClicked: sidebar.host.toggleSidebar()
        background: Rectangle {
            radius: 7
            color: sidebarButton.down ? Qt.rgba(1, 1, 1, 0.16) : sidebarButton.hovered ? Qt.rgba(1, 1, 1, 0.08) : "transparent"
        }
        contentItem: Item {
            SymbolIcon {
                anchors.centerIn: parent
                size: Look.sidebarSymbol
                source: Look.icon("symbol-sidebar")
                color: Qt.rgba(1, 1, 1, 0.85)
            }
        }
    }

    SearchField {
        id: search
        x: pane.x + Look.searchSide
        y: Look.searchTop
        width: pane.width - 2 * Look.searchSide
        height: Look.searchHeight
        dark: true
        controlSize: Design.Large
        leftPadding: Look.searchTextX

        // Weather's own field: a dark capsule in the pane, the accent's ring round it while
        // it is typed in.
        background: Item {
            Rectangle {
                anchors.fill: parent
                radius: height / 2
                color: Look.searchFill
            }
            FocusRing {
                anchors.fill: parent
                visible: search.activeFocus
                radius: height / 2
                color: Tokens.darkColors.accent
            }
            Glyph {
                x: Look.searchGlyphCentre - width / 2
                anchors.verticalCenter: parent.verticalCenter
                name: "magnifier"
                size: search.metrics.fieldsFontSizeSearchGlyph
                color: Look.secondary
            }
        }
        placeholderText: "Search for a city or airport"
        onTextChanged: {
            sidebar.resultIndex = 0;
            if (text.trim() === "") {
                sidebar.results = [];
                sidebar.searchCleared();
            } else {
                searchTimer.restart();
            }
        }
        onCleared: sidebar.clearSearch()
        Keys.onDownPressed: sidebar.resultIndex = Math.min(sidebar.results.length - 1, sidebar.resultIndex + 1)
        Keys.onUpPressed: sidebar.resultIndex = Math.max(0, sidebar.resultIndex - 1)
        Keys.onReturnPressed: if (sidebar.results.length > 0) sidebar.resultChosen(sidebar.results[sidebar.resultIndex])
        Keys.onEnterPressed: if (sidebar.results.length > 0) sidebar.resultChosen(sidebar.results[sidebar.resultIndex])
        Keys.onEscapePressed: sidebar.clearSearch()
    }
    Timer {
        id: searchTimer
        interval: 250
        onTriggered: {
            const asked = search.text.trim();
            if (asked.length < 2)
                return;
            sidebar.searchBusy = true;
            sidebar.host.searchCities(asked, (found, failed) => {
                if (search.text.trim() !== asked)
                    return;
                sidebar.searchBusy = false;
                sidebar.searchFailed = failed;
                sidebar.results = found;
            });
        }
    }

    // ---- the places kept ----------------------------------------------------------------
    ListView {
        id: places
        visible: !sidebar.searching
        x: pane.x + Look.listSide
        y: search.y + search.height + 12
        width: pane.width - 2 * Look.listSide
        height: pane.y + pane.height - y - 9
        clip: true
        spacing: Look.cardSpacing
        boundsBehavior: Flickable.StopAtBounds
        model: sidebar.host.placeList
        T.ScrollBar.vertical: ScrollBar { dark: true }

        delegate: PlaceCard {
            id: placeCard
            required property var modelData
            width: places.width
            name: modelData.name
            here: modelData.here === true
            problem: modelData.problem || ""
            entry: sidebar.host.revision >= 0 ? sidebar.host.entryFor(modelData.key) : null
            fahrenheit: sidebar.host.fahrenheit
            halves: sidebar.host.halves
            highlighted: sidebar.host.shownKey === modelData.key && !sidebar.host.previewing
            onClicked: sidebar.placeChosen(modelData.key)

            TapHandler {
                acceptedButtons: Qt.RightButton
                onTapped: {
                    cardMenu.key = placeCard.modelData.key;
                    cardMenu.here = placeCard.here;
                    cardMenu.popup();
                }
            }
        }
    }

    Menu {
        id: cardMenu
        property string key
        property bool here
        MenuItem {
            text: "Delete"
            enabled: !cardMenu.here
            onTriggered: sidebar.host.removePlace(cardMenu.key)
        }
        MenuSeparator {}
        MenuItem {
            text: "Move Up"
            enabled: !cardMenu.here
            onTriggered: sidebar.host.movePlace(cardMenu.key, -1)
        }
        MenuItem {
            text: "Move Down"
            enabled: !cardMenu.here
            onTriggered: sidebar.host.movePlace(cardMenu.key, 1)
        }
    }

    // ---- the search's results -------------------------------------------------------------
    ListView {
        id: resultList
        visible: sidebar.searching
        x: pane.x + Look.listSide
        y: search.y + search.height + 12
        width: pane.width - 2 * Look.listSide
        height: pane.y + pane.height - y - 9
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: sidebar.results
        currentIndex: sidebar.resultIndex
        T.ScrollBar.vertical: ScrollBar { dark: true }

        delegate: T.ItemDelegate {
            id: row
            required property var modelData
            required property int index
            width: resultList.width
            height: Look.resultHeight
            hoverEnabled: true
            onClicked: sidebar.resultChosen(modelData)
            onHoveredChanged: if (hovered) sidebar.resultIndex = index
            background: Rectangle {
                radius: 8
                color: row.index === sidebar.resultIndex ? Qt.rgba(1, 1, 1, 0.1) : "transparent"
            }
            contentItem: Text {
                leftPadding: Look.resultTextX
                rightPadding: Look.resultTextX
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
                textFormat: Text.StyledText
                text: "<font color='#ffffff'>" + row.modelData.name.replace(/&/g, "&amp;").replace(/</g, "&lt;")
                      + (row.modelData.region ? ", " + row.modelData.region.replace(/&/g, "&amp;").replace(/</g, "&lt;") : "")
                      + "</font> " + (row.modelData.country || "").replace(/&/g, "&amp;").replace(/</g, "&lt;")
                color: Qt.rgba(1, 1, 1, 0.6)
                font.pixelSize: Look.resultTextSize
            }
        }
    }
    Text {
        visible: sidebar.searching && sidebar.results.length === 0 && !searchTimer.running && !sidebar.searchBusy
        x: pane.x + 20
        y: resultList.y + 10
        width: pane.width - 40
        wrapMode: Text.Wrap
        text: sidebar.searchFailed ? "Search isn’t available. Check your internet connection." : "No Results"
        color: Look.secondary
        font.pixelSize: 13
    }
}
