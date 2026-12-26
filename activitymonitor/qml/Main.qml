pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import QtQuick.Templates as T
import QtCore
import WaveOS.Design
import WaveOSActivityMonitor

// Activity Monitor's window: one toolbar along the top with the window's
// buttons, the title and what is listed under it (My Processes), Stop and Info on one
// capsule, the action menu, the five tabs and Search; under it the table of processes,
// sorted by the column whose heading was clicked; and at the foot the tab's figures and
// graph, in a box in the middle. The window draws its own frame; its toolbar is part of
// it.
Window {
    id: window

    // The tabs' columns: the role each shows, its heading, its width (as measured; the
    // process's name takes what is left), and how it is written. Columns that Linux has
    // nothing for (Kind, % GPU, GPU Time, Ports, App Nap, 12 hr Power, the packet counts of
    // each process) are left out.
    readonly property var tabs: [
        { title: "CPU", columns: [
            { key: "cpu", title: "% CPU", width: 92, kind: "percent" },
            { key: "cpuTime", title: "CPU Time", width: 87, kind: "time" },
            { key: "threads", title: "Threads", width: 77, kind: "count" },
            { key: "wakeups", title: "Idle Wake Ups", width: 115, kind: "count" },
            { key: "pid", title: "PID", width: 57, kind: "pid" },
            { key: "user", title: "User", width: 110, kind: "text" } ] },
        { title: "Memory", columns: [
            { key: "memory", title: "Memory", width: 100, kind: "memory" },
            { key: "compressed", title: "Compressed Memory", width: 140, kind: "memory" },
            { key: "threads", title: "Threads", width: 77, kind: "count" },
            { key: "pid", title: "PID", width: 57, kind: "pid" },
            { key: "user", title: "User", width: 110, kind: "text" } ] },
        { title: "Energy", columns: [
            { key: "energy", title: "Energy Impact", width: 125, kind: "percent" },
            { key: "wakeups", title: "Idle Wake Ups", width: 115, kind: "count" },
            { key: "preventingSleep", title: "Preventing Sleep", width: 140, kind: "yesno" },
            { key: "pid", title: "PID", width: 57, kind: "pid" },
            { key: "user", title: "User", width: 110, kind: "text" } ] },
        { title: "Disk", columns: [
            { key: "bytesWritten", title: "Bytes Written", width: 120, kind: "bytes" },
            { key: "bytesRead", title: "Bytes Read", width: 120, kind: "bytes" },
            { key: "pid", title: "PID", width: 57, kind: "pid" },
            { key: "user", title: "User", width: 110, kind: "text" } ] },
        { title: "Network", columns: [
            { key: "sent", title: "Sent Bytes", width: 110, kind: "bytes" },
            { key: "received", title: "Rcvd Bytes", width: 110, kind: "bytes" },
            { key: "pid", title: "PID", width: 57, kind: "pid" },
            { key: "user", title: "User", width: 110, kind: "text" } ] },
    ]
    // The View menu's choices, as Monitor numbers them; the toolbar's subtitle.
    readonly property var filterNames: ["All Processes", "All Processes, Hierarchically", "My Processes", "System Processes",
                                        "Other User Processes", "Active Processes", "Inactive Processes",
                                        "Windowed Processes", "Selected Processes"]

    readonly property int tab: prefs.tab
    readonly property var columns: tabs[tab].columns
    // The process chosen in the table, by its number (rows move as they are sorted).
    property int selectedPid: -1
    readonly property int selectedRow: { monitor.updated; table.count; return monitor.rowOf(selectedPid); }
    readonly property alias signalDialog: signalSheet
    readonly property bool canQuit: selectedPid > 1 && selectedRow >= 0

    function chooseTab(index) {
        prefs.tab = index;
        // Each tab keeps the column it was sorted by.
        const sort = JSON.parse(prefs.sorts)[index] || { key: index === 0 ? "cpu" : tabs[index].columns[0].key, descending: true };
        monitor.sortKey = sort.key;
        monitor.sortDescending = sort.descending;
    }
    function sortBy(key) {
        if (monitor.sortKey === key) {
            monitor.sortDescending = !monitor.sortDescending;
        } else {
            monitor.sortKey = key;
            // Names and users from A, figures from the largest.
            monitor.sortDescending = !(key === "name" || key === "user");
        }
        const sorts = JSON.parse(prefs.sorts);
        sorts[tab] = { key: monitor.sortKey, descending: monitor.sortDescending };
        prefs.sorts = JSON.stringify(sorts);
    }
    function setFilter(index) {
        if (index === 8) {
            monitor.kept = selectedPid > 0 ? [selectedPid] : [];
        }
        monitor.filter = index;
        prefs.filter = index;
    }
    function format(kind, value) {
        switch (kind) {
        case "percent": return Number(value).toFixed(1);
        case "time": return monitor.formatTime(value);
        case "pid": return String(value);
        case "count": return Number(value).toLocaleString(Qt.locale(), "f", 0);
        case "memory": return monitor.formatBytes(value, true);
        case "bytes": return value < 0 ? "" : monitor.formatBytes(value, false);
        case "yesno": return value ? "Yes" : "No";
        }
        return String(value);
    }
    function quitSelected() {
        if (!canQuit) {
            return;
        }
        const info = monitor.inspect(selectedPid);
        quitAlert.pid = selectedPid;
        quitAlert.title = "Are you sure you want to quit this process?";
        quitAlert.message = "Do you really want to quit “" + info.name + "”?"
            + (info.own ? "" : " It is another user's: you will be asked for an administrator's password.");
        quitAlert.open();
    }
    function inspectSelected() {
        if (selectedPid < 0 || selectedRow < 0) {
            return;
        }
        const component = Qt.createComponent("WaveOSActivityMonitor", "Inspector");
        const inspector = component.createObject(null, { pid: selectedPid, host: window });
        inspector.show();
    }
    function focusSearch() {
        toolbar.searching = true;
        searchField.forceActiveFocus();
    }

    width: Look.windowWidth
    height: Look.windowHeight
    minimumWidth: Look.windowMinimumWidth
    minimumHeight: Look.windowMinimumHeight
    visible: true
    title: "Activity Monitor"
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"

    Settings {
        id: prefs
        property int tab: 0
        property int filter: 2
        property int interval: 5000
        // Each tab's sorting, as JSON: [{key, descending}, ...].
        property string sorts: "[]"
    }
    Component.onCompleted: {
        monitor.filter = prefs.filter;
        monitor.interval = prefs.interval;
        chooseTab(startTab > 0 && startTab < 5 ? startTab : prefs.tab);
    }

    Binding {
        target: Tokens
        property: "dark"
        value: forcedAppearance === "dark"
        when: forcedAppearance === "dark" || forcedAppearance === "light"
    }

    AppMenuBar {
        host: window
        prefs: prefs
    }
    Shortcut {
        sequences: [StandardKey.Close]
        onActivated: window.close()
    }
    Shortcut {
        sequences: [StandardKey.Quit]
        onActivated: Qt.quit()
    }
    Shortcut {
        sequences: [StandardKey.Find]
        onActivated: window.focusSearch()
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
            }

            ProcessTable {
                id: table
                y: Look.toolbarHeight
                width: parent.width
                height: parent.height - y - Look.footerHeight
                host: window
            }

            // The footer: the tab's figures, under a hairline.
            Rectangle {
                y: parent.height - Look.footerHeight
                width: parent.width
                height: 1
                color: Tokens.dark ? Look.footerLineDark : Look.footerLineLight
            }
            Footer {
                y: parent.height - Look.footerHeight + 1
                width: parent.width
                height: Look.footerHeight - 1
                tab: window.tab
            }

            // The toolbar.
            Item {
                id: toolbar
                width: parent.width
                height: Look.toolbarHeight

                property bool searching: monitor.search !== ""

                WindowMover {
                    anchors.fill: parent
                }
                WindowControls {
                    x: Look.controlsX - Tokens.windowLooks.standard.padding
                    y: Look.toolbarHeight / 2 - height / 2
                }
                WindowTitle {
                    x: Look.titleX
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Activity Monitor"
                    subtitle: window.filterNames[monitor.filter]
                }

                Row {
                    x: Look.buttonsX
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 10

                    ToolbarGroup {
                        anchors.verticalCenter: parent.verticalCenter
                        controlSize: Design.Large
                        ToolbarButton {
                            controlSize: Design.Large
                            icon.source: "qrc:/symbols/stop.svg"
                            enabled: window.canQuit
                            onClicked: window.quitSelected()
                            ToolTip { text: "Quit Process"; visible: parent.hovered }
                        }
                        ToolbarButton {
                            controlSize: Design.Large
                            icon.source: "qrc:/symbols/info-circle.svg"
                            enabled: window.selectedRow >= 0
                            onClicked: window.inspectSelected()
                            ToolTip { text: "Inspect Process"; visible: parent.hovered }
                        }
                    }
                    PullDownButton {
                        anchors.verticalCenter: parent.verticalCenter
                        toolbar: true
                        controlSize: Design.Large
                        icon.source: "qrc:/symbols/more.svg"
                        menu: actionMenu
                    }
                }

                SegmentedControl {
                    id: tabsControl
                    x: Math.max(Look.buttonsX + 140, (parent.width - width) / 2 + 5)
                    anchors.verticalCenter: parent.verticalCenter
                    width: Look.tabsWidth
                    toolbar: true
                    controlSize: Design.Large
                    model: window.tabs.map(t => t.title)
                    currentIndex: window.tab
                    onActivated: index => window.chooseTab(index)
                }

                ToolbarButton {
                    anchors.right: parent.right
                    anchors.rightMargin: Look.searchEnd
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !toolbar.searching
                    controlSize: Design.Large
                    icon.source: "qrc:/symbols/magnifier.svg"
                    onClicked: window.focusSearch()
                }
                SearchField {
                    id: searchField
                    anchors.right: parent.right
                    anchors.rightMargin: Look.searchEnd
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(Look.searchFieldWidth, parent.width - tabsControl.x - tabsControl.width - 16)
                    visible: toolbar.searching
                    toolbar: true
                    controlSize: Design.Large
                    placeholderText: "Search"
                    onTextChanged: monitor.search = text
                    // As macOS: Escape empties the field first, a second closes it.
                    Keys.onEscapePressed: {
                        if (text.length > 0) {
                            clear();
                        } else {
                            toolbar.searching = false;
                            table.forceActiveFocus();
                        }
                    }
                    onActiveFocusChanged: if (!activeFocus && text === "") toolbar.searching = false
                }
            }
        }

        // The line just inside a dark window (none in Light).
        Rectangle {
            anchors.fill: parent
            radius: frame.radius
            color: "transparent"
            border.width: 1
            border.color: Tokens.colors.windowRim
        }
    }

    // The action menu, the toolbar's ellipsis.
    Menu {
        id: actionMenu
        popupType: T.Popup.Window
        MenuItem { text: "Inspect Process"; shortcut: "⌃I"; enabled: window.selectedRow >= 0; onTriggered: window.inspectSelected() }
        MenuItem { text: "Quit Process"; shortcut: "⌥⌃Q"; enabled: window.canQuit; onTriggered: window.quitSelected() }
        MenuItem { text: "Send Signal to Process…"; enabled: window.canQuit; onTriggered: signalSheet.open() }
        MenuSeparator {}
        MenuItem { text: "Update Now"; onTriggered: monitor.refresh() }
    }

    // Every edge and corner resizes the window.
    ResizeEdges { anchors.fill: parent; thickness: Look.resizeEdge }

    // Stop's question: Quit asks the process to finish (SIGTERM), Force Quit ends it at once
    // (SIGKILL).
    Alert {
        id: quitAlert
        property int pid: -1
        parent: content
        buttons: ["Quit", "Force Quit", "Cancel"]
        defaultButton: 0
        onButtonClicked: index => {
            if (index === 0 || index === 1) {
                const error = monitor.signal(pid, index === 0 ? 15 : 9);
                if (error !== "") {
                    failure.message = error;
                    failure.open();
                }
            }
        }
    }
    Alert {
        id: failure
        parent: content
        title: "The process couldn't be quit."
        buttons: ["OK"]
    }
    Connections {
        target: monitor
        function onSignalFailed(pid, message) {
            failure.message = message;
            failure.open();
        }
    }

    // Send Signal to Process: the signal chosen from a pop-up button, on a sheet.
    Sheet {
        id: signalSheet
        parent: content
        width: 360

        readonly property var signals: [
            { name: "Hangup (SIGHUP)", number: 1 }, { name: "Interrupt (SIGINT)", number: 2 },
            { name: "Quit (SIGQUIT)", number: 3 }, { name: "Abort (SIGABRT)", number: 6 },
            { name: "Kill (SIGKILL)", number: 9 }, { name: "User Defined 1 (SIGUSR1)", number: 10 },
            { name: "User Defined 2 (SIGUSR2)", number: 12 }, { name: "Alarm (SIGALRM)", number: 14 },
            { name: "Terminate (SIGTERM)", number: 15 }, { name: "Continue (SIGCONT)", number: 18 },
            { name: "Stop (SIGSTOP)", number: 19 }
        ]

        Column {
            width: parent.width
            spacing: 14

            Text {
                width: parent.width
                text: "Send a signal to “" + (window.selectedRow >= 0 ? monitor.inspect(window.selectedPid).name : "") + "”:"
                wrapMode: Text.Wrap
                font.pixelSize: 13
                font.weight: Font.DemiBold
                color: Tokens.colors.labelsPrimary
            }
            Row {
                spacing: 8
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Signal:"
                    font.pixelSize: 13
                    color: Tokens.colors.labelsPrimary
                }
                PopUpButton {
                    id: signalChoice
                    width: 230
                    model: signalSheet.signals.map(s => s.name)
                    currentIndex: 8
                }
            }
            Row {
                anchors.right: parent.right
                spacing: 8
                PushButton {
                    text: "Cancel"
                    onClicked: signalSheet.close()
                }
                PushButton {
                    text: "Send"
                    style: PushButton.Preferred
                    onClicked: {
                        signalSheet.close();
                        const error = monitor.signal(window.selectedPid, signalSheet.signals[signalChoice.currentIndex].number);
                        if (error !== "") {
                            failure.message = error;
                            failure.open();
                        }
                    }
                }
            }
        }
    }
}
