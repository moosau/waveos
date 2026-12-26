pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSStore

// The Store's window, as WaveOS's: the design system's sidebar at the left (the search
// field, the pages, the account), and the page chosen filling the rest, under no toolbar of
// its own: the traffic lights sit on the sidebar's glass, and an app's page has Back
// floating at its top. The window draws its own frame, as the Store's does, with the
// kit's corners and shadow.
Window {
    id: window

    width: Look.windowWidth
    height: Look.windowHeight
    minimumWidth: Look.windowMinimumWidth
    minimumHeight: Look.windowMinimumHeight
    visible: true
    title: "Store"
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"

    // ---- where the window is ---------------------------------------------------------
    //
    // What has been opened, in order: a page of the sidebar (or search results) first, then
    // any app or list opened from it, which Back goes back from. Each is {kind, ...}:
    // discover, create, work, play, develop, categories, updates; search {text}; list
    // {title, packages | categories}; app {key}. The pages stay as they were under one
    // opened over them, so Back finds them scrolled where they were.
    ListModel {
        id: trail
    }
    readonly property var here: trail.count > 0 ? JSON.parse(trail.get(trail.count - 1).entry) : ({ kind: "" })
    // An app's page scrolled past its Get: the window shows the app's bar over it.
    readonly property bool appBarShown: here.kind === "app" && page !== null && page.scrolledPast === true
    readonly property var root: trail.count > 0 ? JSON.parse(trail.get(0).entry) : ({ kind: "" })
    // The page showing (the top one), for the scroll edge and an app's bar.
    property Item page: null

    function showPage(id) {
        trail.clear();
        trail.append({ entry: JSON.stringify({ kind: id }) });
    }
    function push(entry) {
        trail.append({ entry: JSON.stringify(entry) });
    }
    function openApp(key) {
        if (key)
            push({ kind: "app", key: key });
    }
    function openList(title, what) {
        push(Object.assign({ kind: "list", title: title }, what));
    }
    function goBack() {
        if (trail.count > 1)
            trail.remove(trail.count - 1);
    }
    function search(text) {
        sidebar.field.text = text;
        trail.clear();
        trail.append({ entry: JSON.stringify({ kind: "search", text: text }) });
    }
    function focusSearch() {
        sidebar.field.forceActiveFocus();
        sidebar.field.selectAll();
    }
    function sourceOf(kind) {
        switch (kind) {
        case "discover": return "pages/DiscoverPage.qml";
        case "create": case "work": case "play": case "develop": return "pages/ThemePage.qml";
        case "categories": return "pages/CategoriesPage.qml";
        case "updates": return "pages/UpdatesPage.qml";
        case "search": return "pages/SearchPage.qml";
        case "list": return "pages/ListPage.qml";
        case "app": return "pages/AppPage.qml";
        }
        return "";
    }

    // Where it opens: Discover, or what WAVEOS_STORE_PAGE names (discover, updates,
    // categories, create..., search:<words>, app:<key>), or the app a link names.
    Component.onCompleted: {
        if (startPage.startsWith("search:"))
            search(startPage.slice(7));
        else if (startPage.startsWith("app:")) {
            showPage("discover");
            openApp(startPage.slice(4));
        } else
            showPage(startPage !== "" && sourceOf(startPage) !== "" ? startPage : "discover");
        if (startLink !== "")
            openLinkWhenReady.link = startLink;
    }
    QtObject {
        id: openLinkWhenReady
        property string link
        readonly property bool ready: store.ready && link !== ""
        onReadyChanged: if (ready) {
            window.openApp(store.keyForLink(link));
            link = "";
        }
    }
    Connections {
        target: door
        function onOpenRequested(link) {
            if (link !== "")
                openLinkWhenReady.link = link;
            window.show();
            window.raise();
            window.requestActivate();
        }
    }

    // Something could not be installed, removed or updated: an alert says what.
    Connections {
        target: store
        function onFailed(key, action, message) {
            const app = store.app(key);
            const name = app.name || "the app";
            const verb = action === "install" ? "installed" : action === "remove" ? "removed"
                       : action === "open" ? "opened" : "updated";
            failure.title = "“" + name + "” couldn’t be " + verb + ".";
            failure.message = message;
            failure.open();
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
    Shortcut {
        sequences: [StandardKey.Quit]
        onActivated: Qt.quit()
    }

    // ---- the window's frame ----------------------------------------------------------

    readonly property var panel: Tokens.sidebarLooks.panel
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

            // The window's background, with a hole where the sidebar's glass is: the
            // desktop shows through the glass, blurred, and round it is the window's colour,
            // as the Store's window has it.
            WindowBackground {
                anchors.fill: parent
                sidebar: sidebar
            }

            // The pages: the one on top shows; those under it wait for Back.
            Item {
                id: pageArea
                x: Look.sidebarRight
                width: parent.width - x
                height: parent.height

                Repeater {
                    id: pages
                    model: trail

                    Loader {
                        id: loader
                        required property string entry
                        required property int index
                        readonly property var args: JSON.parse(entry)
                        anchors.fill: parent
                        visible: index === trail.count - 1
                        onLoaded: {
                            if (visible)
                                window.page = item;
                            if (startScroll > 0)
                                scrollLater.start();
                        }
                        Timer {
                            id: scrollLater
                            interval: 6000
                            onTriggered: loader.item.contentY = Math.min(startScroll, loader.item.contentHeight - loader.item.height)
                        }
                        onVisibleChanged: if (visible) window.page = item
                        Component.onCompleted: {
                            const props = Object.assign({ host: window }, args);
                            delete props.kind;
                            if (args.kind === "create" || args.kind === "work" || args.kind === "play" || args.kind === "develop")
                                props.theme = args.kind;
                            if (args.kind === "app") {
                                props.appKey = args.key;
                                delete props.key;
                            }
                            setSource(window.sourceOf(args.kind), props);
                        }
                    }
                }
            }

            // WaveOS's scroll edge: what scrolls under the top of the window fades into it.
            Rectangle {
                id: edge
                readonly property color bg: Tokens.colors.windowBackground
                x: pageArea.x
                width: pageArea.width
                height: Look.edgeFade
                visible: window.page !== null && window.page.contentY > 1 && !window.appBarShown
                gradient: Gradient {
                    GradientStop { position: 0; color: edge.bg }
                    GradientStop { position: 0.55; color: Qt.rgba(edge.bg.r, edge.bg.g, edge.bg.b, 0.94) }
                    GradientStop { position: 1; color: Qt.rgba(edge.bg.r, edge.bg.g, edge.bg.b, 0) }
                }
            }

            // The top of the window moves it, where nothing else is.
            WindowMover {
                x: pageArea.x
                width: pageArea.width
                height: Look.edgeFade
            }

            // An app's page's bar once its Get has scrolled away, as WaveOS's: the page
            // darkens under a grey band (Look.appBarShade), and on it the icon and name, in
            // white, in the middle, and Get at the right, before Share.
            Loader {
                active: window.appBarShown
                x: pageArea.x
                width: pageArea.width
                height: Look.appBarHeight
                sourceComponent: Item {
                    Rectangle {
                        anchors.fill: parent
                        gradient: Gradient {
                            GradientStop { position: 0; color: Qt.rgba(0, 0, 0, Look.appBarShade[0]) }
                            GradientStop { position: Look.appBarShadeMiddle; color: Qt.rgba(0, 0, 0, Look.appBarShade[1]) }
                            GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0) }
                        }
                    }
                    Row {
                        anchors.centerIn: parent
                        spacing: 8
                        AppIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            size: Look.barIcon
                            source: window.page ? window.page.app.icon || "" : ""
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: window.page ? window.page.app.name || "" : ""
                            color: "white"
                            font.pixelSize: Look.barNameSize
                            font.weight: Font.DemiBold
                        }
                    }
                    GetButton {
                        anchors.right: parent.right
                        anchors.rightMargin: Look.appBarGetEnd
                        y: Look.backY + Look.backSize / 2 - height / 2
                        appKey: window.here.key || ""
                        prominent: true
                    }
                }
            }

            // Share, on an app's page: its link copied, or its website opened.
            GlassButton {
                implicitHeight: Look.backSize
                symbolSize: 16
                id: shareButton
                visible: window.here.kind === "app" && window.page !== null && !!window.page.shareLink
                x: pageArea.x + pageArea.width - width - Look.shareEnd
                y: Look.backY
                symbol: Look.sym("share")
                onClicked: shareMenu.popup(shareButton, shareButton.width - 160, shareButton.height + 6)

                Menu {
                    id: shareMenu
                    popupType: T.Popup.Window
                    MenuItem {
                        text: "Copy Link"
                        onTriggered: store.copyText(window.page.shareLink)
                    }
                    MenuItem {
                        text: "Open Website"
                        enabled: window.page !== null && !!window.page.app && (window.page.app.homepage || "") !== ""
                        onTriggered: store.openUrl(window.page.app.homepage)
                    }
                }
            }

            GlassButton {
                implicitHeight: Look.backSize
                symbolSize: 16
                visible: trail.count > 1
                x: Look.sidebarRight + Look.backX
                y: Look.backY
                symbol: Look.sym("store-back")
                onClicked: window.goBack()
            }

            Sidebar {
                id: sidebar
                width: Look.sidebarRight + window.panel.margin
                height: parent.height
                current: window.root.kind === "search" ? "" : window.root.kind
                updateCount: store.updates.length
                onPageChosen: (id) => window.showPage(id)
                onSearched: (text) => window.search(text)
                menu: suggestions
            }

            WindowControls {
                x: Look.controlsX
                y: Look.controlsCentre - height / 2
            }

            Suggestions {
                id: suggestions
                field: sidebar.field
                x: window.panel.margin + Look.searchInset
                y: Look.searchTop + Look.searchHeight + Look.suggestionsGap
                width: sidebar.field.width + Look.suggestionsExtra
                onPicked: (text) => window.search(text)
            }
        }

        // The line just inside a dark window, as WaveOS draws it (none in Light).
        Rectangle {
            anchors.fill: parent
            radius: frame.radius
            color: "transparent"
            border.width: 1
            border.color: Tokens.colors.windowRim
        }
    }

    // Every edge and corner resizes the window.
    ResizeEdges { anchors.fill: parent; thickness: Look.resizeEdge }

    Alert {
        id: failure
        parent: content
        buttons: ["OK"]
    }
}
