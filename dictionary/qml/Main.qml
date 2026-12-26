pragma ComponentBehavior: Bound
import QtCore
import QtQuick
import QtQuick.Effects
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSDictionary
import "lookup.js" as Lookup

// The Dictionary window: the sidebar lists the words starting with what is typed in the
// search field (from the system's word list, offline); the toolbar has "Dictionary" and how
// many were found, Back and Forward, and the search field; under it the sources as tabs (All,
// Dictionary, Thesaurus, Wikipedia) and the entry (EntryView). Definitions and the thesaurus
// come from Wiktionary and the article from Wikipedia, online: this computer has no
// dictionary of its own.
Window {
    id: window

    Settings {
        id: prefs
        property string source: "all"
        property real textScale: 1
        property int windowWidth: Look.windowWidth
        property int windowHeight: Look.windowHeight
        property bool sidebarShown: true
    }

    // What is typed, and the words starting with it.
    property string typed: ""
    readonly property var matches: typed.trim() !== "" ? WordList.matching(typed, Look.sidebarLimit) : history
    readonly property int found: typed.trim() !== "" ? WordList.countMatching(typed) : 0
    // The words looked up, latest first, shown while nothing is typed.
    property var history: []
    // Back and Forward.
    property var backStack: []
    property var forwardStack: []

    // The entry shown: {word, definitions, ipa, syllables, thesaurus, wikipedia}.
    property var entry: ({ word: "", definitions: null, ipa: "", syllables: "", thesaurus: [], wikipedia: null })
    property int pending: 0
    readonly property bool loading: pending > 0
    property bool offline: false
    property var nearest: []
    property int lookups: 0

    function lookUp(word, keepHistory) {
        word = String(word).trim();
        if (word === "")
            return;
        if (entry.word !== "" && entry.word !== word && !keepHistory) {
            backStack = backStack.concat([entry.word]);
            forwardStack = [];
        }
        // Words chosen (not those looked up while typing, nor by Back) are the recents.
        if (!keepHistory)
            history = [word].concat(history.filter(w => w !== word)).slice(0, 30);
        const ticket = ++lookups;
        entry = { word: word, definitions: null, ipa: "", syllables: "", thesaurus: [], wikipedia: null };
        nearest = WordList.contains(word) ? [] : WordList.nearest(word, 8);
        offline = false;
        pending = 3;
        const merge = changes => {
            if (ticket !== lookups)
                return;
            entry = Object.assign({}, entry, changes);
        };
        const finished = status => {
            if (ticket !== lookups)
                return;
            if (status === 0)
                offline = true;
            pending -= 1;
        };
        Lookup.definitions(word, (parts, status) => {
            // A capitalised word may be listed under its lower case.
            if (parts === null && status !== 0 && word !== word.toLowerCase()) {
                Lookup.definitions(word.toLowerCase(), (lower, again) => {
                    merge({ definitions: lower });
                    finished(again);
                });
                return;
            }
            merge({ definitions: parts });
            finished(status);
        });
        Lookup.details(word, result => {
            merge({ ipa: result.ipa, syllables: result.syllables, thesaurus: result.thesaurus });
            finished(200);
        });
        Lookup.wikipedia(word, (article, status) => {
            merge({ wikipedia: article });
            finished(status);
        });
    }
    function goBack() {
        if (backStack.length === 0)
            return;
        const word = backStack[backStack.length - 1];
        forwardStack = [entry.word].concat(forwardStack);
        backStack = backStack.slice(0, -1);
        lookUp(word, true);
    }
    function goForward() {
        if (forwardStack.length === 0)
            return;
        const word = forwardStack[0];
        backStack = backStack.concat([entry.word]);
        forwardStack = forwardStack.slice(1);
        lookUp(word, true);
    }
    function setSource(source) {
        prefs.source = source;
    }
    function bigger() {
        prefs.textScale = Math.min(2, prefs.textScale + 0.1);
    }
    function smaller() {
        prefs.textScale = Math.max(0.7, prefs.textScale - 0.1);
    }
    function focusSearch() {
        search.forceActiveFocus();
        search.selectAll();
    }
    function toggleSidebar() {
        prefs.sidebarShown = !prefs.sidebarShown;
    }
    // A word asked for from outside: on the command line or as dict://word.
    function openRequest(text) {
        const word = decodeURIComponent(String(text).replace(/^dict:\/*/, ""));
        if (word !== "") {
            search.text = word;
            lookUp(word);
        }
    }

    readonly property bool sidebarShown: prefs.sidebarShown
    readonly property string source: prefs.source
    // Where what is beside the sidebar begins: its glass's edge.
    readonly property real contentX: prefs.sidebarShown ? Look.sidebarWidth - sidebar.look.margin : 0

    title: entry.word !== "" ? entry.word : "Dictionary"
    width: prefs.windowWidth
    height: prefs.windowHeight
    minimumWidth: Look.windowMinimumWidth
    minimumHeight: Look.windowMinimumHeight
    visible: true
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"

    onClosing: {
        if (visibility !== Window.Maximized) {
            prefs.windowWidth = width;
            prefs.windowHeight = height;
        }
    }
    Component.onCompleted: {
        if (requestedWord !== "")
            openRequest(requestedWord);
        else
            search.forceActiveFocus();
    }
    Connections {
        target: dictionaryService
        function onRequested(word) {
            window.openRequest(word);
            window.raise();
            window.requestActivate();
        }
    }

    Binding {
        target: Tokens
        property: "dark"
        value: forcedAppearance === "dark"
        when: forcedAppearance === "dark" || forcedAppearance === "light"
    }

    AppMenuBar {
        host: window
    }

    readonly property color shadowColor: Tokens.windowShadow[0].color
    readonly property color hairlineColor: (Tokens.dark ? Tokens.shadowsDarkSecondary : Tokens.windowShadow)[1].color
    WindowShadow {
        window: window
        shown: window.visibility !== Window.Maximized && window.visibility !== Window.FullScreen
        radius: Tokens.windowRadius
        blur: Tokens.windowShadow[0].blur
        offset: Tokens.windowShadow[0].y
        strength: window.shadowColor.a
        edge: window.hairlineColor.a
    }

    Item {
        id: frame
        anchors.fill: parent
        readonly property real radius: window.visibility === Window.Maximized || window.visibility === Window.FullScreen ? 0 : Tokens.windowRadius

        Rectangle {
            id: shape
            anchors.fill: parent
            radius: frame.radius
            visible: false
            layer.enabled: true
        }

        Item {
            id: content
            anchors.fill: parent
            layer.enabled: frame.radius > 0
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: shape
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1
            }

            WindowBackground {
                anchors.fill: parent
                sidebar: prefs.sidebarShown ? sidebar : null
                color: Tokens.dark ? Tokens.colors.windowBackground : "#ffffff"
            }

            // ---- the sidebar: the words ----------------------------------------------------
            SidebarPanel {
                id: sidebar
                visible: prefs.sidebarShown
                width: Look.sidebarWidth
                height: parent.height
                showsControls: false

                Item {
                    width: parent.width
                    height: Look.sidebarTop - sidebar.look.margin - sidebar.look.padding[0]
                    WindowMover { anchors.fill: parent }
                }
                ListView {
                    id: words
                    width: parent.width
                    height: sidebar.height - Look.sidebarTop - sidebar.look.margin
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: window.matches
                    T.ScrollBar.vertical: ScrollBar {}
                    header: SidebarSectionHeader {
                        visible: window.typed.trim() === "" && window.history.length > 0
                        height: visible ? implicitHeight : 0
                        width: words.width
                        text: "Recents"
                        showsDisclosure: false
                    }
                    delegate: SidebarItem {
                        id: wordRow
                        required property string modelData
                        width: words.width
                        height: Look.sidebarRowHeight
                        labelInset: Look.sidebarLabelInset
                        text: modelData
                        highlighted: modelData === window.entry.word
                        // Dictionary's list is a search suggestion list, not a place: the
                        // word under the pointer is marked on a grey pill and its name
                        // stays black.
                        selectionColor: Tokens.colors.labelsPrimary
                        background: SquircleRect {
                            visible: wordRow.highlighted
                            radius: wordRow.look.radius
                            color: Qt.rgba(Tokens.colors.controlFill.r, Tokens.colors.controlFill.g, Tokens.colors.controlFill.b,
                                           Look.sidebarSelection * (wordRow.windowActive ? 1 : 0.5))
                        }
                        onClicked: window.lookUp(modelData)
                    }
                }
                Text {
                    width: parent.width
                    visible: window.typed.trim() !== "" && window.matches.length === 0
                    horizontalAlignment: Text.AlignHCenter
                    topPadding: 20
                    text: "No Words"
                    color: Tokens.colors.labelsTertiary
                    font.pixelSize: 13
                }
            }

            // ---- the toolbar -------------------------------------------------------------------
            Item {
                id: toolbar
                width: parent.width
                height: Look.toolbarHeight

                WindowMover { anchors.fill: parent }

                ToolbarButton {
                    id: sidebarButton
                    visible: !prefs.sidebarShown
                    x: 84
                    anchors.verticalCenter: parent.verticalCenter
                    controlSize: Look.toolbarSize
                    icon.source: Look.sym("sidebar")
                    onClicked: window.toggleSidebar()
                }
                WindowTitle {
                    x: prefs.sidebarShown ? window.contentX + Look.titleGap : 136
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(0, trailing.x - x - 12)
                    clip: true
                    text: "Dictionary"
                    subtitle: window.typed.trim() !== "" ? window.found + " found" : ""
                }
                Row {
                    id: trailing
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8
                    ToolbarGroup {
                        controlSize: Look.toolbarSize
                        divided: true
                        anchors.verticalCenter: parent.verticalCenter
                        ToolbarButton {
                            controlSize: Look.toolbarSize
                            glyph: "chevronLeft"
                            enabled: window.backStack.length > 0
                            onClicked: window.goBack()
                        }
                        ToolbarButton {
                            controlSize: Look.toolbarSize
                            glyph: "chevronRight"
                            enabled: window.forwardStack.length > 0
                            onClicked: window.goForward()
                        }
                    }
                    SearchField {
                        id: search
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.max(140, Math.min(Look.searchWidth, toolbar.width - window.contentX - 260))
                        toolbar: true
                        controlSize: Look.toolbarSize
                        onTextChanged: {
                            window.typed = text;
                            typing.restart();
                        }
                        onAccepted: {
                            typing.stop();
                            window.lookUp(window.matches.length > 0 && window.matches[0].toLowerCase() === text.trim().toLowerCase() ? window.matches[0] : text);
                        }
                        // As macOS: Escape empties the field first, then leaves it.
                        Keys.onEscapePressed: if (!search.clearFirst()) search.focus = false
                        Keys.onDownPressed: words.forceActiveFocus()
                    }
                }
                // Typing looks up the first word found a moment after the typing stops.
                Timer {
                    id: typing
                    interval: 450
                    onTriggered: {
                        const text = search.text.trim();
                        if (text === "")
                            return;
                        window.lookUp(window.matches.length > 0 ? window.matches[0] : text, true);
                    }
                }
            }

            // ---- the sources ------------------------------------------------------------------
            Row {
                id: tabs
                x: window.contentX + Look.tabsGap
                y: Look.tabsCentre - height / 2
                spacing: Look.tabSpacing
                visible: window.entry.word !== ""
                Repeater {
                    model: [["all", "All"], ["dictionary", "Dictionary"], ["thesaurus", "Thesaurus"], ["wikipedia", "Wikipedia"]]
                    T.AbstractButton {
                        id: tab
                        required property var modelData
                        readonly property bool chosen: window.source === modelData[0]
                        height: Look.tabHeight
                        width: label.implicitWidth + 20
                        focusPolicy: Qt.NoFocus
                        onClicked: window.setSource(modelData[0])
                        background: Rectangle {
                            radius: 5
                            color: tab.chosen ? Qt.rgba(Tokens.colors.controlFill.r, Tokens.colors.controlFill.g, Tokens.colors.controlFill.b, Tokens.dark ? 0.16 : Look.tabFill)
                                   : "transparent"
                        }
                        contentItem: Text {
                            id: label
                            text: tab.modelData[1]
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            color: tab.chosen ? Tokens.colors.labelsPrimary : Tokens.colors.labelsSecondary
                            font.pixelSize: Look.tabSize
                        }
                    }
                }
            }
            // The line under them runs the window's width, the sidebar's glass over it: it
            // shows in the glass's margin too.
            Rectangle {
                visible: tabs.visible
                x: window.contentX
                y: Look.tabsBottom
                width: parent.width - x
                height: 1
                color: Tokens.colors.labelsQuaternary
            }
            Rectangle {
                visible: tabs.visible && prefs.sidebarShown
                y: Look.tabsBottom
                width: sidebar.look.margin
                height: 1
                color: Tokens.colors.labelsQuaternary
            }

            EntryView {
                visible: window.entry.word !== ""
                x: window.contentX
                y: Look.tabsBottom + 1
                width: parent.width - x
                height: parent.height - y
                host: window
                source: window.source
                textScale: prefs.textScale
            }
            ProgressCircle {
                visible: window.loading && window.entry.definitions === null && window.entry.wikipedia === null
                x: window.contentX + (parent.width - window.contentX - width) / 2
                y: Look.tabsBottom + 80
                indeterminate: true
            }
            Column {
                visible: window.entry.word === ""
                x: window.contentX + 40
                width: parent.width - x - 40
                y: (parent.height - height) / 2
                spacing: 8
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: "Type a word to look it up."
                    color: Tokens.colors.labelsTertiary
                    font.pixelSize: 20
                    font.weight: Font.DemiBold
                }
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    text: "Definitions come from Wiktionary and articles from Wikipedia, online. "
                          + (WordList.available ? "The " + WordList.count.toLocaleString(Qt.locale(), "f", 0) + " words of the spelling dictionary are listed as you type, offline." : "")
                    color: Tokens.colors.labelsTertiary
                    font.pixelSize: 12
                }
            }

            WindowControls {
                x: Look.controlsX
                y: Look.controlsCentre - height / 2
            }
        }

        Rectangle {
            anchors.fill: parent
            radius: frame.radius
            color: "transparent"
            border.width: 1
            border.color: Tokens.colors.windowRim
        }
    }

    ResizeEdges { anchors.fill: parent; thickness: Look.resizeEdge }

    Shortcut { sequences: [StandardKey.Quit]; onActivated: Qt.quit() }
    Shortcut { sequences: ["Ctrl+["]; onActivated: window.goBack() }
    Shortcut { sequences: ["Ctrl+]"]; onActivated: window.goForward() }
}
