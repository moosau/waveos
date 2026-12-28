import QtQuick
import QtQuick.Effects
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSSettings

// The left side of the window: the design system's sidebar (its Liquid Wave inside the
// window's edge, the window's buttons on it), and on it a search field and, under it in one
// list that scrolls, the account and the panes, in blocks. Each pane is a SidebarItem with
// the kit's icon tile before its name, as Settings marks its panes. A pane that is a
// page of another (`under`) is left out of the list unless a search finds it, and while it
// shows, the other pane's row is the one chosen.
SidebarPanel {
    id: sidebar

    // The panes: [{title, icon, colorName, group, under, was}], in order. A new `group` starts a
    // block.
    required property var panes
    property int current: 0

    readonly property string filter: search.text.trim().toLowerCase()
    // Room for the list: what the glass leaves under the search field.
    readonly property real listHeight: height - 2 * look.margin - look.padding[0]
                                       - (showsControls ? look.controlsHeight : 0) - look.padding[2]
                                       - searchBox.height
    // The row chosen: the pane showing, or the pane it is a page of.
    readonly property string chosenTitle: {
        const pane = panes[current];
        return pane ? (pane.under || pane.title) : "";
    }

    function chooseTitled(title) {
        const index = sidebar.panes.findIndex(pane => pane.title === title);
        if (index >= 0)
            sidebar.choose(index);
    }
    // View > Search: the keys go to the search field, its text chosen.
    function focusSearch() {
        search.forceActiveFocus();
        search.selectAll();
        resultIndex = -1;
    }
    function choose(index) {
        // The keys leave the search field for the list.
        search.focus = false;
        resultIndex = -1;
        current = index;
    }

    // ---- search, as macOS 26/27 System Settings has it ------------------------------------
    // While the field has the keys and nothing is typed, the list offers Suggestions and
    // the panes visited lately, under their headings; once something is typed, the panes
    // that match are listed (a page under another with its pane's name beside it). The
    // first result opens with Return; Up and Down move the mark; Escape empties the field
    // first and a second Escape leaves it.
    readonly property bool searchFocused: search.activeFocus
    readonly property bool browsing: searchFocused && filter.length === 0
    // Panes that match what is typed: [{ index, subtitle }].
    readonly property var results: {
        if (filter.length === 0)
            return [];
        const out = [];
        for (let i = 0; i < panes.length; ++i) {
            const pane = panes[i];
            if (!pane)
                continue;
            const parent = pane.under ? panes.find(p => p.title === pane.under) : null;
            const haystack = [pane.title, pane.was ?? "", parent ? parent.title : "", parent ? (parent.was ?? "") : ""]
                .join("\n").toLowerCase();
            if (haystack.includes(filter))
                out.push({ index: i, subtitle: parent ? parent.title : "" });
        }
        return out;
    }
    // macOS's Suggestions over the empty, focused field.
    readonly property var suggestions: ["Displays", "Privacy & Security", "Bluetooth", "Desktop & Dock"]
        .map(title => panes.findIndex(pane => pane.title === title && !pane.under))
        .filter(i => i >= 0)
    // The panes opened lately, latest first (their titles).
    property var recentTitles: []
    // Suggestions and Recents as one list of rows: [{ index, group, groupStart }].
    readonly property var browseEntries: {
        const out = [];
        for (const i of suggestions)
            out.push({ index: i, group: "Suggestions", groupStart: out.length === 0 });
        let first = true;
        for (const title of recentTitles) {
            const i = panes.findIndex(pane => pane.title === title && !pane.under);
            if (i < 0 || suggestions.includes(i))
                continue;
            out.push({ index: i, group: "Recents", groupStart: first });
            first = false;
        }
        return out;
    }
    // The marked row: an index into `results` while typing (-1: none marked, Return opens
    // the first), or into `browseEntries` while browsing.
    property int resultIndex: -1

    function remember(title) {
        if (!title)
            return;
        const next = [title];
        for (const t of recentTitles)
            if (t !== title && next.length < 10)
                next.push(t);
        recentTitles = next;
    }
    function revealResult() {
        if (filter.length > 0) {
            if (resultIndex >= 0 && resultIndex < results.length)
                list.positionViewAtIndex(results[resultIndex].index, ListView.Contain);
        } else if (browsing && resultIndex >= 0 && resultIndex < browseEntries.length) {
            list.positionViewAtIndex(browseEntries[resultIndex].index, ListView.Contain);
        }
    }
    function moveResult(by) {
        if (filter.length > 0) {
            if (results.length === 0)
                return false;
            resultIndex = Math.max(0, Math.min(results.length - 1, resultIndex + by));
            revealResult();
            return true;
        }
        if (browsing) {
            if (browseEntries.length === 0)
                return false;
            const base = resultIndex < 0 ? (by > 0 ? -1 : 0) : resultIndex;
            resultIndex = Math.max(0, Math.min(browseEntries.length - 1, base + by));
            revealResult();
            return true;
        }
        return false;
    }
    // Return: opens the marked result, or the first, and clears the search as System
    // Settings does.
    function activateResult() {
        if (filter.length > 0) {
            if (results.length === 0)
                return;
            const at = resultIndex >= 0 && resultIndex < results.length ? resultIndex : 0;
            // Read the pane before emptying the field, which empties `results` with it.
            const index = results[at].index;
            search.clear();
            choose(index);
        } else if (browsing && resultIndex >= 0 && resultIndex < browseEntries.length) {
            const index = browseEntries[resultIndex].index;
            search.clear();
            choose(index);
        }
    }

    // What is shown is what was opened lately: whatever way a pane is chosen (the list, a
    // search result, Back and Forward, the menu bar, another pane's row), `current` moves.
    onCurrentChanged: {
        const pane = panes[current];
        if (pane)
            remember(pane.under || pane.title);
    }
    Component.onCompleted: {
        const pane = panes[current];
        if (pane)
            remember(pane.under || pane.title);
    }

    Item {
        id: searchBox
        width: parent.width
        height: Look.searchTop + search.height + Look.searchBottom

        // The kit's search field, drawn as Settings' sidebar draws its own: round ends, no border, a faint fill (the kit's
        // secondary fill), and the accent's ring round it while it is typed in.
        SearchField {
            id: search
            x: Look.searchInset
            y: Look.searchTop
            width: parent.width - 2 * Look.searchInset
            height: Look.searchHeight
            controlSize: Look.searchSize
            leftPadding: Look.searchTextInset
            // As macOS: typing filters; Up and Down move through the results (or through
            // Suggestions and Recents over an empty field); Return opens the marked one (or
            // the first); Escape empties the field first, and on an empty field leaves it.
            onTextChanged: sidebar.resultIndex = -1
            onActiveFocusChanged: {
                sidebar.resultIndex = -1;
                // Suggestions and Recents (or the first results) start at the list's top,
                // wherever it was scrolled to.
                if (activeFocus)
                    list.positionViewAtBeginning();
            }
            onAccepted: sidebar.activateResult()
            Keys.onDownPressed: (event) => { event.accepted = sidebar.moveResult(1); }
            Keys.onUpPressed: (event) => { event.accepted = sidebar.moveResult(-1); }
            Keys.onEscapePressed: {
                if (search.text.length > 0) {
                    search.clear();
                } else {
                    search.focus = false;
                }
            }

            background: Item {
                SquircleRect {
                    anchors.fill: parent
                    radius: height / 2
                    color: Tokens.colors.fillsOpaqueSecondary
                }
                FocusRing {
                    anchors.fill: parent
                    visible: search.activeFocus
                    radius: height / 2
                    color: Tokens.colors.accent
                }
                Glyph {
                    x: Look.searchGlyphInset
                    anchors.verticalCenter: parent.verticalCenter
                    name: "magnifier"
                    size: search.metrics.fieldsFontSizeSearchGlyph
                    color: Tokens.colors.labelsSecondary
                }
            }
        }

        // Nothing matched what is typed (the sidebar list below is empty).
        Text {
            visible: sidebar.filter.length > 0 && sidebar.results.length === 0
            y: searchBox.height + 14
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: "No Results"
            color: Tokens.colors.labelsSecondary
            font.pixelSize: WindowMetrics.body
        }
    }

    ListView {
        id: list
        width: parent.width
        height: sidebar.listHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: sidebar.panes
        T.ScrollBar.vertical: ScrollBar {}
        // Keep the selected parent visible for deep links and history navigation.
        // Do not disturb manual scrolling or keyboard search results.
        function revealSelection() {
            if (sidebar.browsing || sidebar.filter.length)
                return;
            const index = sidebar.panes.findIndex(p => p.title === sidebar.chosenTitle);
            if (index >= 0)
                positionViewAtIndex(index, ListView.Contain);
        }
        // The account header settles after model creation. Start at the top before
        // scrolling just far enough to expose a deep link.
        function revealInitial() {
            positionViewAtBeginning();
            revealSelection();
        }
        Component.onCompleted: Qt.callLater(list.revealInitial)
        Connections {
            target: sidebar
            function onChosenTitleChanged() { Qt.callLater(list.revealSelection); }
            function onFilterChanged() { Qt.callLater(list.revealSelection); }
        }

        // The account signed in, at the top of the list as Settings has its account: its picture in a circle, its name, and under
        // the name what kind of account it is; pressed, Users & Groups. Under it, while
        // there is an update to tell of, a row that does.
        header: Column {
            width: ListView.view.width
            onHeightChanged: if (!sidebar.filter.length && !sidebar.browsing) Qt.callLater(list.revealInitial)

            Item {
                id: account

                readonly property var user: accounts.current

                width: parent.width
                height: Look.accountHeight
                // Hidden while the search shows its Suggestions and Recents in the list's
                // place, as System Settings does.
                visible: sidebar.filter.length === 0 && !sidebar.browsing

                TapHandler {
                    onTapped: sidebar.chooseTitled("Users & Groups")
                }

                Item {
                    id: picture
                    x: Look.accountInset
                    y: Look.accountPictureTop
                    width: Look.accountPicture
                    height: Look.accountPicture

                    Image {
                        id: face
                        anchors.fill: parent
                        visible: false
                        source: account.user.icon ? encodeURI("file://" + account.user.icon) : ""
                        sourceSize: Qt.size(width * 2, height * 2)
                        fillMode: Image.PreserveAspectCrop
                        cache: false
                    }
                    Rectangle {
                        id: round
                        anchors.fill: parent
                        radius: width / 2
                        visible: false
                        layer.enabled: true
                    }
                    MultiEffect {
                        anchors.fill: parent
                        visible: face.status === Image.Ready
                        source: face
                        maskEnabled: true
                        maskSource: round
                        maskThresholdMin: 0.5
                        maskSpreadAtMin: 1
                    }
                    // No picture: the person symbol on a grey circle, as WaveOS draws an
                    // account without one.
                    Rectangle {
                        anchors.fill: parent
                        visible: face.status !== Image.Ready
                        radius: width / 2
                        color: Tokens.colors.graysGray

                        SymbolIcon {
                            anchors.centerIn: parent
                            size: Math.round(Look.accountPicture * 0.55)
                            source: "image://icon/user-symbolic"
                            color: Tokens.colors.labelsWhite
                        }
                    }
                }

                Column {
                    anchors.verticalCenter: picture.verticalCenter
                    x: picture.x + picture.width + Look.accountGap
                    spacing: Look.accountLineGap
                    width: parent.width - x - Look.accountInset

                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: account.user.fullName || account.user.name || qsTr("Local User")
                        color: Tokens.colors.labelsPrimary
                        font: Tokens.bodyEmphasized
                    }
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: account.user.admin ? "Administrator" : "Standard Account"
                        color: Tokens.colors.labelsSecondary
                        font.pixelSize: Tokens.formLooks.subtitleFont.size
                        font.weight: Tokens.bodyRegular.weight
                    }
                }
            }

            // Under the account, as Settings tells of something to be done there:
            // while there is an update to install, one going on, or one waiting for a
            // restart, whether or not the shell's dialog was put off or hidden. Pressed,
            // Software Update. A red badge with the count, as WaveOS's, while something is
            // waiting to be done.
            Item {
                id: updateBox

                readonly property string status: updates.status
                readonly property string says: status === "running" ? "Updating WaveOS…"
                    : status === "done" ? "Restart to Finish Updating"
                    : updates.available ? "Software Update Available"
                    : ""

                width: parent.width
                visible: says !== "" && sidebar.filter.length === 0 && !sidebar.browsing
                height: visible ? Look.sidebarGroupGap + updateItem.height : 0

                SidebarItem {

                    // Settings' own sidebar keeps its size, whatever Appearance's sidebar size.

                    controlSize: Design.Medium
                    id: updateItem
                    y: Look.sidebarGroupGap
                    width: parent.width
                    text: updateBox.says
                    // The pane's own row in the list shows it chosen; this one is a way there.
                    rightPadding: look.inset + (badge.visible ? badge.width + Tokens.formLooks.titleSpacing * 2 : look.padding[1])
                    onPicked: sidebar.chooseTitled("Software Update")

                    Rectangle {
                        id: badge
                        visible: updateBox.status !== "running"
                        anchors {
                            right: parent.right
                            rightMargin: updateItem.look.inset
                            verticalCenter: parent.verticalCenter
                        }
                        width: Math.max(height, count.implicitWidth + 2 * Tokens.formLooks.titleSpacing * 2)
                        height: Look.updateBadge
                        radius: height / 2
                        color: Tokens.colors.accentsRed

                        Text {
                            id: count
                            anchors.centerIn: parent
                            text: "1"
                            color: Tokens.colors.labelsWhite
                            font: Tokens.calloutEmphasized
                        }
                    }
                }
            }
        }

        delegate: Column {
            id: entry
            required property int index
            required property var modelData

            readonly property bool typing: sidebar.filter.length > 0
            readonly property bool browseMode: sidebar.browsing
            // Where this pane stands in the results (typing) or in Suggestions and
            // Recents (browsing), or -1.
            readonly property int resultPosition: typing
                ? sidebar.results.findIndex(found => found.index === entry.index) : -1
            readonly property int browsePosition: browseMode
                ? sidebar.browseEntries.findIndex(row => row.index === entry.index) : -1
            readonly property var result: resultPosition >= 0 ? sidebar.results[resultPosition] : null
            // A page of another pane is listed only when a search finds it; while the empty
            // field has the keys, only Suggestions and Recents show.
            readonly property bool matches: typing ? resultPosition >= 0
                                            : browseMode ? browsePosition >= 0
                                            : !modelData.under
            // A gap before the first pane of each block (the first one too, under the
            // account), unless a search has flattened them.
            readonly property bool startsGroup: !typing && !browseMode
                                                && (index === 0 || sidebar.panes[index - 1].group !== modelData.group)
            // Suggestions / Recents head their groups, as System Settings heads them.
            readonly property bool sectionStart: browseMode && browsePosition >= 0
                                                 && sidebar.browseEntries[browsePosition].groupStart
            readonly property string sectionTitle: sectionStart
                                                 ? sidebar.browseEntries[browsePosition].group : ""

            width: ListView.view.width
            visible: matches
            height: matches ? implicitHeight : 0

            Item {
                width: 1
                height: entry.startsGroup ? Look.sidebarGroupGap
                      : entry.sectionStart ? (entry.browsePosition === 0 ? Look.sidebarSectionGap : Look.sidebarSectionGapWide)
                      : 0
            }
            Text {
                visible: entry.sectionStart
                height: visible ? Look.sidebarSectionHeight : 0
                x: Look.sidebarSectionInset
                verticalAlignment: Text.AlignVCenter
                text: entry.sectionTitle
                color: Tokens.colors.labelsSecondary
                font.pixelSize: WindowMetrics.caption
                font.weight: Font.DemiBold
            }
            SidebarItem {
                // Settings' own sidebar keeps its size, whatever Appearance's sidebar size.
                controlSize: Design.Medium
                id: item
                width: entry.width
                text: entry.modelData.title
                // Chosen while browsing and searching: the pane chosen when the list is
                // whole; the marked result (Up/Down) while filtering, or the first on Return.
                highlighted: entry.typing || entry.browseMode
                             ? (entry.resultPosition >= 0 ? entry.resultPosition === sidebar.resultIndex
                                : entry.browsePosition >= 0 && entry.browsePosition === sidebar.resultIndex)
                             : entry.modelData.title === sidebar.chosenTitle
                // A page under another shows which pane it belongs to beside its name.
                detail: entry.typing && entry.result ? entry.result.subtitle : ""
                accentSelection: true
                // The kit's item has a symbol or a picture before its name; Settings
                // has the icon tile, laid where the symbol would be, 6 inside the selection,
                // and the name 6 after it (Look.sidebarIconInset, Look.sidebarIconGap).
                leftPadding: look.inset + Look.sidebarIconInset + tile.width + Look.sidebarIconGap
                // On the press, not the release, as a list on WaveOS chooses. Choosing a
                // result empties the search field first, as System Settings does.
                onPicked: {
                    if (sidebar.filter.length > 0)
                        search.clear();
                    sidebar.choose(entry.index);
                }

                AccessoryIcon {
                    id: tile
                    x: item.look.inset + Look.sidebarIconInset
                    anchors.verticalCenter: parent.verticalCenter
                    source: Look.icon(entry.modelData.icon)
                    colorName: entry.modelData.colorName
                }
            }
        }
    }
}
