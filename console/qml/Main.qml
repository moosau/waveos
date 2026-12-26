pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import QtQuick.Templates as T
import QtQuick.Dialogs as Dialogs
import QtCore
import WaveOS.Design
import WaveOSConsole

// Console's window: the sidebar's glass at the left with the device (this
// computer) under Devices and the reports under Reports; the toolbar with the title and
// how many messages there are, Start (Pause while streaming), Now, Clear, Reload, Info and
// Share, each a round button with its name under it, and Search; a second row with the
// sidebar's button and All Messages and Errors and Faults; then the list, and under it the
// detail pane of the message or report chosen.
//
// The device's messages stream from the moment Start is clicked, as Console's do; system.log
// is the journal since the computer started; Crash Reports are the crashes systemd-coredump
// caught, each with its report, and Log Reports the reports WaveOS writes.
Window {
    id: window

    // What the sidebar has chosen: "device", "boot" (system.log), "crash", "log".
    property string view: "device"
    readonly property bool messages: view === "device" || view === "boot"
    property var reportList: []
    property int selectedRow: -1
    property bool sidebarShown: true
    property bool detailShown: true
    // Follows new messages while the list is at its end.
    property bool following: true

    readonly property real contentX: sidebarShown ? Look.sidebarWidth : 0

    function choose(name) {
        view = name;
        selectedRow = -1;
        if (name === "device") {
            journal.source = "stream";
        } else if (name === "boot") {
            journal.source = "boot";
        } else {
            journal.source = "";
            reportList = journal.reports(name);
        }
        following = true;
    }
    function reload() {
        if (view === "boot") {
            journal.reload();
        } else if (!messages) {
            reportList = journal.reports(view);
        }
        selectedRow = -1;
    }
    function copySelected() {
        if (messages && selectedRow >= 0) {
            Clipboard.text = journal.text([selectedRow]);
        } else if (!messages && selectedRow >= 0) {
            Clipboard.text = journal.report(view, reportList[selectedRow].id);
        }
    }
    function allText() {
        if (messages) {
            return journal.text([]);
        }
        return selectedRow >= 0 ? journal.report(view, reportList[selectedRow].id) : "";
    }
    function saveAs() {
        saveDialog.open();
    }
    function focusSearch() {
        search.forceActiveFocus();
        search.selectAll();
    }
    function toggleStreaming() {
        if (view !== "device") {
            choose("device");
        }
        journal.streaming = !journal.streaming;
    }
    function goToNow() {
        following = true;
        if (table.list) {
            table.list.positionViewAtEnd();
        }
    }

    width: Look.windowWidth
    height: Look.windowHeight
    minimumWidth: Look.windowMinimumWidth
    minimumHeight: Look.windowMinimumHeight
    visible: true
    title: "Console"
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"

    Component.onCompleted: {
        choose(startView !== "" ? startView : "device");
        if (startStreaming) {
            journal.streaming = true;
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
    Shortcut { sequences: [StandardKey.Close]; onActivated: window.close() }
    Shortcut { sequences: [StandardKey.Quit]; onActivated: Qt.quit() }
    Shortcut { sequences: [StandardKey.Find]; onActivated: window.focusSearch() }
    Shortcut { sequences: [StandardKey.Copy]; onActivated: window.copySelected() }

    Connections {
        target: journal
        function onAppended() {
            if (window.following) {
                if (table.list) {
                    table.list.positionViewAtEnd();
                }
            }
        }
    }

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

            WindowBackground {
                anchors.fill: parent
                sidebar: window.sidebarShown ? sidebar : null
            }

            // The list and the detail pane.
            Item {
                id: main
                x: window.contentX
                y: Look.ruleY
                width: parent.width - x
                height: parent.height - y

                MessageTable {
                    id: table
                    width: parent.width
                    height: window.detailShown ? divider.y : parent.height
                    host: window
                }

                // The line between the list and the detail pane, which drags.
                Rectangle {
                    id: divider
                    visible: window.detailShown
                    y: Math.max(120, Math.min(parent.height - 80, Look.detailTop - Look.ruleY))
                    width: parent.width
                    height: 1
                    color: Tokens.colors.labelsQuaternary
                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -3
                        cursorShape: Qt.SizeVerCursor
                        drag.target: divider
                        drag.axis: Drag.YAxis
                        drag.minimumY: 120
                        drag.maximumY: main.height - 80
                    }
                }

                Detail {
                    visible: window.detailShown
                    y: divider.y + 1
                    width: parent.width
                    height: parent.height - y
                    host: window
                }
            }

            // The second row: the sidebar's button and the two lists.
            Item {
                x: window.contentX
                y: Look.ruleY - Look.secondRowHeight
                width: parent.width - x
                height: Look.secondRowHeight

                Row {
                    x: 8
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 3

                    T.AbstractButton {
                        width: 24
                        height: 22
                        anchors.verticalCenter: parent.verticalCenter
                        ToolTip { text: (window.sidebarShown ? "Hide Sidebar" : "Show Sidebar") + "  ⌃⌥S"; visible: parent.hovered }
                        onClicked: window.sidebarShown = !window.sidebarShown
                        contentItem: SymbolIcon {
                            source: "qrc:/symbols/sidebar.svg"
                            size: 14
                            color: Tokens.colors.labelsSecondary
                        }
                    }
                    // The lists start 8 after the sidebar's button.
                    Item {
                        width: 2
                        height: 1
                    }
                    Repeater {
                        model: ["All Messages", "Errors and Faults"]
                        T.AbstractButton {
                            id: pill
                            required property string modelData
                            required property int index
                            readonly property bool chosen: journal.errorsOnly === (index === 1)
                            anchors.verticalCenter: parent.verticalCenter
                            enabled: window.messages
                            implicitWidth: implicitContentWidth + leftPadding + rightPadding
                            height: 20
                            leftPadding: 10
                            rightPadding: 10
                            onClicked: journal.errorsOnly = index === 1
                            background: Rectangle {
                                radius: 6
                                visible: pill.chosen && pill.enabled
                                color: Qt.rgba(Tokens.colors.controlFill.r, Tokens.colors.controlFill.g, Tokens.colors.controlFill.b, 0.12)
                            }
                            contentItem: Text {
                                text: pill.modelData
                                font.pixelSize: Look.fontSize
                                verticalAlignment: Text.AlignVCenter
                                color: pill.chosen && pill.enabled ? Tokens.colors.labelsPrimary : Tokens.colors.labelsSecondary
                                opacity: pill.enabled ? 1 : 0.5
                            }
                        }
                    }
                }

                // What the search looks in, while there is one, as Console shows it.
                Row {
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6
                    visible: window.messages && search.text !== ""
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Search in"
                        font.pixelSize: 12
                        color: Tokens.colors.labelsSecondary
                    }
                    PopUpButton {
                        id: fieldChoice
                        anchors.verticalCenter: parent.verticalCenter
                        controlSize: Design.Small
                        width: 104
                        readonly property var fields: ["any", "process", "subsystem", "message", "pid"]
                        model: ["Any", "Process", "Subsystem", "Message", "PID"]
                        currentIndex: fields.indexOf(journal.searchField)
                        onActivated: index => journal.searchField = fields[index]
                    }
                }
                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 1
                    color: Tokens.colors.labelsQuaternary
                }
            }

            // The toolbar.
            Item {
                id: toolbar
                x: window.contentX
                width: parent.width - x
                height: Look.ruleY - Look.secondRowHeight

                WindowMover {
                    anchors.fill: parent
                }
                WindowTitle {
                    x: Look.titleX - window.contentX + (window.sidebarShown ? 0 : 90)
                    // The title's own line is centred with the buttons, how many messages
                    // there are under it.
                    y: Look.toolbarCentre - Tokens.windowLooks.titleBar.titleFont.lineHeight / 2
                    text: "Console"
                    subtitle: window.messages
                              ? (journal.loading ? "Loading…" : Number(journal.shown).toLocaleString(Qt.locale(), "f", 0)
                                 + (journal.shown === 1 ? " message" : " messages"))
                              : window.reportList.length + (window.reportList.length === 1 ? " report" : " reports")
                }

                Row {
                    anchors.right: search.left
                    anchors.rightMargin: Look.toolbarEnd
                    LabeledButton {
                        symbol: journal.streaming ? "pause" : "start"
                        label: journal.streaming ? "Pause" : "Start"
                        onClicked: window.toggleStreaming()
                    }
                    LabeledButton {
                        symbol: "now"
                        label: "Now"
                        enabled: window.messages
                        onClicked: window.goToNow()
                    }
                    LabeledButton {
                        symbol: "clear"
                        label: "Clear"
                        enabled: window.messages && journal.total > 0
                        onClicked: journal.clear()
                    }
                    LabeledButton {
                        symbol: "reload"
                        label: "Reload"
                        enabled: window.view !== "device"
                        onClicked: window.reload()
                    }
                    LabeledButton {
                        symbol: "info-fill"
                        label: "Info"
                        onClicked: window.detailShown = !window.detailShown
                    }
                    LabeledButton {
                        id: shareButton
                        symbol: "share"
                        label: "Share"
                        onClicked: shareMenu.popup(shareButton, 0, shareButton.height)
                    }
                }

                SearchField {
                    id: search
                    anchors.right: parent.right
                    anchors.rightMargin: Look.searchEnd
                    y: Look.toolbarCentre - height / 2
                    width: Math.min(Look.searchWidth, Math.max(120, parent.width - 520))
                    toolbar: true
                    controlSize: Design.Large
                    placeholderText: "Search"
                    enabled: window.messages
                    onTextChanged: searchDelay.restart()
                    // As macOS: Escape empties the field first, then leaves it.
                    Keys.onEscapePressed: if (!search.clearFirst()) search.focus = false
                    Timer {
                        id: searchDelay
                        interval: 250
                        onTriggered: journal.search = search.text
                    }
                }
            }

            SidebarPanel {
                id: sidebar
                visible: window.sidebarShown
                width: Look.sidebarWidth
                height: parent.height
                showsControls: false

                Item {
                    width: parent.width
                    height: sidebar.height - 2 * sidebar.look.margin - sidebar.look.padding[0]
                    // From the window's top to here.
                    readonly property real offset: sidebar.look.margin + sidebar.look.padding[0]

                    WindowMover {
                        width: parent.width
                        height: Look.devicesHeaderY - parent.offset - 10
                    }
                    Heading {
                        y: Look.devicesHeaderY - parent.offset - height / 2
                        text: "Devices"
                    }
                    Place {
                        y: Look.deviceY - parent.offset - height / 2
                        name: "device"
                        text: journal.deviceName
                        icon.source: "qrc:/symbols/computer.svg"
                    }
                    Heading {
                        y: Look.reportsHeaderY - parent.offset - height / 2
                        text: "Reports"
                    }
                    Place {
                        y: Look.firstReportY - parent.offset - height / 2
                        name: "crash"
                        text: "Crash Reports"
                        icon.source: "qrc:/symbols/warning.svg"
                    }
                    Place {
                        y: Look.firstReportY + Look.sidebarRow - parent.offset - height / 2
                        name: "log"
                        text: "Log Reports"
                        icon.source: "qrc:/symbols/logreport.svg"
                    }
                    Place {
                        y: Look.firstReportY + 2 * Look.sidebarRow - parent.offset - height / 2
                        name: "boot"
                        text: "system.log"
                        icon.source: "qrc:/symbols/document.svg"
                    }
                }
            }

            WindowControls {
                x: Look.controlsX - Tokens.windowLooks.standard.padding
                y: Look.controlsY - height / 2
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

    component Heading: Text {
        x: 18
        font.pixelSize: 11
        font.weight: Font.Bold
        color: Tokens.colors.labelsSecondary
    }
    component Place: SidebarItem {
        property string name
        width: parent.width
        controlSize: Design.Medium
        leadCentre: Look.symbolCentre
        labelInset: Look.nameInset
        highlighted: window.view === name
        onClicked: window.choose(name)
    }

    // A toolbar button with its name under it, as Console's toolbar shows them.
    component LabeledButton: Item {
        id: labeled
        property string symbol
        property string label
        signal clicked()
        width: Look.buttonSpacing
        height: Look.buttonLabelY + 8
        opacity: enabled ? 1 : 0.45

        ToolbarButton {
            anchors.horizontalCenter: parent.horizontalCenter
            y: Look.toolbarCentre - height / 2
            controlSize: Design.Large
            icon.source: "qrc:/symbols/" + labeled.symbol + ".svg"
            enabled: labeled.enabled
            onClicked: labeled.clicked()
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: Look.buttonLabelY - height / 2
            text: labeled.label
            font.pixelSize: 11
            color: Tokens.colors.labelsSecondary
        }
    }

    Menu {
        id: shareMenu
        popupType: T.Popup.Window
        MenuItem { text: "Copy"; onTriggered: Clipboard.text = window.allText() }
        MenuItem { text: "Save As…"; onTriggered: saveDialog.open() }
    }
    Dialogs.FileDialog {
        id: saveDialog
        fileMode: Dialogs.FileDialog.SaveFile
        currentFolder: StandardPaths.writableLocation(StandardPaths.DocumentsLocation)
        selectedFile: currentFolder + (window.messages ? "/Console.log" : "/Report.txt")
        nameFilters: ["Text files (*.log *.txt)", "All files (*)"]
        onAccepted: journal.saveText(selectedFile, window.allText())
    }

    ResizeEdges { anchors.fill: parent; thickness: Look.resizeEdge }
}
