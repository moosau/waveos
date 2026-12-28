pragma ComponentBehavior: Bound
import QtCore
import QtQuick
import QtQuick.Templates as T
import QtMultimedia
import WaveOS.Design
import WaveOSVoiceMemos

// The Voice Memos window: the sidebar (All Recordings, Favorites, Recently
// Deleted), the list of recordings with their dates and lengths and the record button at its
// foot, and the recording chosen beside it: its name and date, its waveform under the red
// playhead, the whole of it in a strip, the time large, and the transport (back 15 seconds,
// play, forward 15) on glass. Recording fills the window with the waveform as it comes in,
// Pause and Done. Trimming frames the part to keep or delete in yellow.
Window {
    id: window

    Settings {
        id: prefs
        property string section: "all"
        property bool sidebarShown: true
        property string selectedId: ""
        property int windowWidth: Look.windowWidth
        property int windowHeight: Look.windowHeight
    }

    readonly property var shown: VoiceMemos.recordings.filter(r => prefs.section === "deleted" ? r.deleted
                                                               : prefs.section === "favorites" ? r.favorite && !r.deleted : !r.deleted)
    readonly property var selected: shown.find(r => r.id === prefs.selectedId) || null
    readonly property bool inDeleted: prefs.section === "deleted"
    readonly property real contentX: prefs.sidebarShown ? Look.sidebarWidth : 0
    readonly property real detailX: contentX + Look.listWidth + 1
    property bool trimming: false
    property real trimFrom: 0
    property real trimTo: 0
    property bool renaming: false

    function select(id) {
        if (prefs.selectedId !== id) {
            player.stop();
            trimming = false;
            renaming = false;
        }
        prefs.selectedId = id;
    }
    function record() {
        player.stop();
        trimming = false;
        VoiceMemos.startRecording();
    }
    function togglePlay() {
        if (!selected)
            return;
        if (player.playbackState === MediaPlayer.PlayingState)
            player.pause();
        else
            player.play();
    }
    function skip(by) {
        player.position = Math.max(0, Math.min(player.duration > 0 ? player.duration : selected.duration, player.position + by));
    }
    function startTrim() {
        if (!selected || inDeleted)
            return;
        player.pause();
        trimming = true;
        trimFrom = 0;
        trimTo = selected.duration;
    }
    function removeSelected() {
        if (!selected)
            return;
        player.stop();
        if (inDeleted)
            eraseAlert.open();
        else
            VoiceMemos.remove(selected.id);
    }
    function toggleSidebar() {
        prefs.sidebarShown = !prefs.sidebarShown;
    }
    function dateText(ms) {
        const d = new Date(ms);
        const today = new Date();
        const time = d.toLocaleTimeString(Qt.locale(), Locale.ShortFormat);
        if (d.toDateString() === today.toDateString())
            return time;
        const yesterday = new Date(today.getTime() - 86400000);
        if (d.toDateString() === yesterday.toDateString())
            return "Yesterday";
        return d.toLocaleDateString(Qt.locale(), "d MMM yyyy");
    }

    Connections {
        target: VoiceMemos
        function onRecordingSaved(id) {
            prefs.section = "all";
            window.select(id);
        }
        function onTrimmed(id, ok) {
            if (!ok)
                failed.show("The recording couldn’t be trimmed.");
            player.source = "";
            player.source = VoiceMemos.urlOf(id);
            if (window.selected) {
                window.trimFrom = 0;
                window.trimTo = window.selected.duration;
            }
        }
        function onErrorChanged() {
            if (VoiceMemos.error !== "")
                failed.show(VoiceMemos.error);
        }
    }

    MediaPlayer {
        id: player
        source: window.selected ? VoiceMemos.urlOf(window.selected.id) : ""
        audioOutput: AudioOutput {}
    }

    title: "Voice Memos"
    width: Math.min(prefs.windowWidth, Screen.desktopAvailableWidth)
    height: Math.min(prefs.windowHeight, Screen.desktopAvailableHeight)
    minimumWidth: Look.windowMinimumWidth
    minimumHeight: Look.windowMinimumHeight
    visible: true
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"

    onClosing: {
        if (VoiceMemos.recording)
            VoiceMemos.stopRecording();
        if (visibility !== Window.Maximized) {
            prefs.windowWidth = width;
            prefs.windowHeight = height;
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
        WindowFrame {
            anchors.fill: parent

            WindowBackground {
                anchors.fill: parent
                sidebar: prefs.sidebarShown && !VoiceMemos.recording ? sidebar : null
                color: Tokens.dark ? Tokens.colors.windowBackground : "#ffffff"
            }

            // ---- the sidebar --------------------------------------------------------------
            SidebarPanel {
                id: sidebar
                visible: prefs.sidebarShown && !VoiceMemos.recording
                width: Look.sidebarWidth
                height: parent.height
                showsControls: false
                Item {
                    width: parent.width
                    height: Look.toolbarHeight - sidebar.look.margin
                    WindowMover { anchors.fill: parent }
                }
                Repeater {
                    model: [["all", "All Recordings", "waveform"], ["favorites", "Favorites", "star"], ["deleted", "Recently Deleted", "trash"]]
                    SidebarItem {
                        required property var modelData
                        width: parent ? parent.width : 0
                        text: modelData[1]
                        icon.source: Look.sym(modelData[2])
                        detail: String(VoiceMemos.recordings.filter(r => modelData[0] === "deleted" ? r.deleted : modelData[0] === "favorites" ? r.favorite && !r.deleted : !r.deleted).length)
                        highlighted: prefs.section === modelData[0]
                        onClicked: {
                            prefs.section = modelData[0];
                            window.trimming = false;
                        }
                    }
                }
            }

            // ---- the list -------------------------------------------------------------------
            Item {
                id: listColumn
                visible: !VoiceMemos.recording
                x: window.contentX
                width: Look.listWidth
                height: parent.height

                WindowMover {
                    width: parent.width
                    height: Look.toolbarHeight
                }
                WindowTitle {
                    x: prefs.sidebarShown ? 14 : 136
                    y: (Look.toolbarHeight - height) / 2
                    width: parent.width - x - 10
                    text: prefs.section === "deleted" ? "Recently Deleted" : prefs.section === "favorites" ? "Favorites" : "All Recordings"
                    subtitle: window.shown.length + (window.shown.length === 1 ? " recording" : " recordings")
                }
                ListView {
                    id: list
                    y: Look.toolbarHeight
                    width: parent.width
                    height: parent.height - y - (window.inDeleted ? 0 : 96)
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: window.shown
                    T.ScrollBar.vertical: ScrollBar {}
                    delegate: T.ItemDelegate {
                        id: row
                        required property var modelData
                        required property int index
                        readonly property bool chosen: modelData.id === prefs.selectedId
                        width: list.width
                        height: Look.rowHeight
                        onClicked: window.select(modelData.id)
                        background: Rectangle {
                            x: 8
                            width: parent.width - 16
                            height: parent.height - 2
                            radius: 8
                            color: row.chosen ? (Window.active ? Tokens.colors.accent : Qt.rgba(Tokens.colors.controlFill.r, Tokens.colors.controlFill.g, Tokens.colors.controlFill.b, 0.1)) : "transparent"
                        }
                        contentItem: Item {
                            readonly property color ink: row.chosen && Window.active ? "white" : Tokens.colors.labelsPrimary
                            readonly property color dim: row.chosen && Window.active ? Qt.rgba(1, 1, 1, 0.8) : Tokens.colors.labelsSecondary
                            Text {
                                x: 22
                                y: 10
                                width: parent.width - 44
                                text: row.modelData.name
                                color: parent.ink
                                font.pixelSize: 14
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }
                            Text {
                                x: 22
                                y: 31
                                text: window.inDeleted ? Math.max(0, 30 - Math.floor((Date.now() - row.modelData.deletedAt) / 86400000)) + " days left"
                                                       : window.dateText(row.modelData.created)
                                color: parent.dim
                                font.pixelSize: Tokens.calloutRegular.pixelSize
                            }
                            Text {
                                anchors.right: parent.right
                                anchors.rightMargin: 22
                                y: 31
                                text: Look.clock(row.modelData.duration)
                                color: parent.dim
                                font.pixelSize: Tokens.calloutRegular.pixelSize
                            }
                            SymbolIcon {
                                visible: row.modelData.favorite
                                anchors.right: parent.right
                                anchors.rightMargin: 22
                                y: 12
                                size: 12
                                source: Look.sym("star-fill")
                                color: row.chosen && Window.active ? "white" : Tokens.colors.accentLabel
                            }
                            Rectangle {
                                visible: !row.chosen
                                x: 22
                                y: Look.rowHeight - 1
                                width: parent.width - 44
                                height: 1
                                color: Tokens.colors.fillsOpaqueTertiary
                            }
                        }
                    }
                }
                Text {
                    anchors.horizontalCenter: list.horizontalCenter
                    y: list.y + 60
                    visible: window.shown.length === 0
                    width: list.width - 40
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    text: window.inDeleted ? "No Recently Deleted Recordings" : prefs.section === "favorites" ? "No Favorites" : "No Recordings"
                    color: Tokens.colors.labelsTertiary
                    font.pixelSize: Tokens.title3Regular.pixelSize
                    font.weight: Font.DemiBold
                }
                PushButton {
                    visible: window.inDeleted && window.shown.length > 0
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: parent.height - height - 16
                    text: "Delete All"
                    onClicked: eraseAllAlert.open()
                }

                // The record button, at the foot of the list: a red disc in a ring.
                T.AbstractButton {
                    id: recordButton
                    visible: !window.inDeleted && !VoiceMemos.enhancing
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: parent.height - 76
                    width: 56
                    height: 56
                    enabled: VoiceMemos.hasInput
                    focusPolicy: Qt.NoFocus
                    onClicked: window.record()
                    background: Rectangle {
                        radius: width / 2
                        color: "transparent"
                        border.width: 3
                        border.color: Tokens.dark ? Qt.rgba(1, 1, 1, 0.75) : Qt.rgba(0, 0, 0, 0.18)
                        Rectangle {
                            anchors.centerIn: parent
                            width: recordButton.down ? 40 : 44
                            height: width
                            radius: width / 2
                            color: recordButton.enabled ? Look.red : Tokens.colors.labelsQuaternary
                        }
                    }
                    ToolTip {
                        visible: recordButton.hovered
                        text: VoiceMemos.hasInput ? "Record (" + VoiceMemos.inputName + ")" : "There is no microphone."
                    }
                }
                // While a recording just stopped is cleaned of the computer's noise, the
                // record button waits and says what it is doing.
                Row {
                    visible: VoiceMemos.enhancing
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: parent.height - 72
                    spacing: 8
                    ProgressCircle {
                        anchors.verticalCenter: parent.verticalCenter
                        controlSize: Design.Small
                        indeterminate: true
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Enhancing Recording…"
                        color: Tokens.colors.labelsSecondary
                        font.pixelSize: Tokens.calloutRegular.pixelSize
                    }
                }
                Text {
                    visible: !window.inDeleted && !VoiceMemos.hasInput
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: parent.height - 16
                    text: "No microphone"
                    color: Tokens.colors.labelsTertiary
                    font.pixelSize: WindowMetrics.caption
                }
            }
            Rectangle {
                visible: !VoiceMemos.recording
                x: window.contentX + Look.listWidth
                width: 1
                height: parent.height
                color: Tokens.colors.fillsOpaqueTertiary
            }

            // ---- the recording chosen -------------------------------------------------------
            Item {
                id: detail
                visible: !VoiceMemos.recording
                x: window.detailX
                width: parent.width - x
                height: parent.height

                WindowMover {
                    width: parent.width
                    height: Look.toolbarHeight
                }
                Row {
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    y: (Look.toolbarHeight - height) / 2
                    spacing: 10
                    visible: window.selected !== null
                    ToolbarGroup {
                        controlSize: Look.toolbarSize
                        visible: !window.inDeleted
                        ToolbarButton {
                            Accessible.name: window.selected && window.selected.favorite ? qsTr("Remove from Favorites") : qsTr("Add to Favorites")
                            controlSize: Look.toolbarSize
                            icon.source: Look.sym(window.selected && window.selected.favorite ? "star-fill" : "star")
                            onClicked: VoiceMemos.setFavorite(window.selected.id, !window.selected.favorite)
                            ToolTip { visible: parent.hovered; text: "Favorite" }
                        }
                        ToolbarButton {
                            Accessible.name: qsTr("Trim Recording")
                            controlSize: Look.toolbarSize
                            icon.source: Look.sym("trim")
                            checkable: true
                            checked: window.trimming
                            onClicked: window.trimming ? window.trimming = false : window.startTrim()
                            ToolTip { visible: parent.hovered; text: "Trim Recording" }
                        }
                        ToolbarButton {
                            Accessible.name: qsTr("Delete Recording")
                            controlSize: Look.toolbarSize
                            icon.source: Look.sym("trash")
                            onClicked: window.removeSelected()
                            ToolTip { visible: parent.hovered; text: "Delete" }
                        }
                    }
                    PushButton {
                        visible: window.inDeleted
                        text: "Recover"
                        onClicked: VoiceMemos.recover(window.selected.id)
                    }
                    PushButton {
                        visible: window.inDeleted
                        text: "Delete Forever"
                        onClicked: eraseAlert.open()
                    }
                }

                Column {
                    visible: window.selected !== null
                    x: Look.stripSide
                    y: Look.toolbarHeight + 8
                    width: parent.width - 2 * Look.stripSide
                    spacing: 2
                    Item {
                        width: parent.width
                        height: nameText.height
                        Text {
                            id: nameText
                            width: parent.width
                            visible: !window.renaming
                            text: window.selected ? window.selected.name : ""
                            color: Tokens.colors.labelsPrimary
                            font.pixelSize: Tokens.title1Regular.pixelSize
                            font.weight: Font.Bold
                            elide: Text.ElideRight
                            TapHandler {
                                enabled: !window.inDeleted
                                onDoubleTapped: window.renaming = true
                            }
                        }
                        TextField {
                            visible: window.renaming
                            width: Math.min(parent.width, 360)
                            controlSize: Design.Large
                            text: window.selected ? window.selected.name : ""
                            onVisibleChanged: if (visible) { forceActiveFocus(); selectAll(); }
                            onAccepted: {
                                VoiceMemos.rename(window.selected.id, text);
                                window.renaming = false;
                            }
                            onActiveFocusChanged: if (!activeFocus && window.renaming) {
                                VoiceMemos.rename(window.selected.id, text);
                                window.renaming = false;
                            }
                            Keys.onEscapePressed: window.renaming = false
                        }
                    }
                    Text {
                        text: window.selected ? new Date(window.selected.created).toLocaleString(Qt.locale(), "d MMMM yyyy 'at' " + Qt.locale().timeFormat(Locale.ShortFormat))
                                                + "   " + Look.clock(window.selected.duration) : ""
                        color: Tokens.colors.labelsSecondary
                        font.pixelSize: WindowMetrics.body
                    }
                }

                Waveform {
                    id: wave
                    visible: window.selected !== null
                    y: Look.toolbarHeight + 76
                    width: parent.width
                    height: Math.max(140, parent.height - y - Look.underBand + Look.rulerHeight)
                    peaks: window.selected ? window.selected.peaks : []
                    perSecond: window.selected && window.selected.duration > 0 && peaks.length > 0
                               ? peaks.length / (window.selected.duration / 1000) : 25
                    position: window.trimming ? window.trimFrom : player.position
                    duration: window.selected ? window.selected.duration : 0
                    onScrubbed: position => player.position = position
                }
                Overview {
                    id: overview
                    visible: window.selected !== null
                    x: Look.stripSide
                    y: wave.y + wave.height + Look.stripGap
                    width: parent.width - 2 * Look.stripSide
                    peaks: window.selected ? window.selected.peaks : []
                    position: player.position
                    duration: window.selected ? Math.max(1, window.selected.duration) : 1
                    trimming: window.trimming
                    trimFrom: window.trimFrom
                    trimTo: window.trimTo
                    onScrubbed: position => player.position = position
                    onTrimChanged: (from, to) => {
                        window.trimFrom = from;
                        window.trimTo = to;
                    }
                }
                Text {
                    visible: window.selected !== null
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: overview.y + overview.height + Look.timerGap
                    text: Look.fine(window.trimming ? window.trimTo - window.trimFrom : player.position)
                    color: Tokens.colors.labelsPrimary
                    font.pixelSize: Look.timerSize
                    font.weight: Font.Bold
                    font.features: { "tnum": 1 }
                }

                // The transport, or in trimming what to do with the part chosen.
                Row {
                    visible: window.selected !== null && !window.trimming
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: parent.height - height - Look.transportFoot
                    Item {
                        width: transport.width
                        height: transport.height
                        LiquidWave { anchors.fill: parent; size: LiquidWave.Small; radius: height / 2 }
                        Row {
                            id: transport
                            leftPadding: Look.transportPadding
                            rightPadding: Look.transportPadding
                            spacing: Look.transportGap
                            GlassButton { Accessible.name: qsTr("Back 15 Seconds"); implicitHeight: Look.transportHeight; style: GlassButton.Plain; symbol: Look.sym("back15"); symbolSize: Look.skipSize; tint: Tokens.colors.labelsSecondary; onClicked: window.skip(-15000) }
                            GlassButton {
                                Accessible.name: player.playbackState === MediaPlayer.PlayingState ? qsTr("Pause") : qsTr("Play")
                                implicitHeight: Look.transportHeight
                                style: GlassButton.Plain
                                symbol: Look.sym(player.playbackState === MediaPlayer.PlayingState ? "pause" : "play")
                                symbolSize: Look.playSize
                                tint: Tokens.colors.labelsPrimary
                                onClicked: window.togglePlay()
                            }
                            GlassButton { Accessible.name: qsTr("Forward 15 Seconds"); implicitHeight: Look.transportHeight; style: GlassButton.Plain; symbol: Look.sym("forward15"); symbolSize: Look.skipSize; tint: Tokens.colors.labelsSecondary; onClicked: window.skip(15000) }
                        }
                    }
                }
                Row {
                    visible: window.trimming
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: parent.height - height - Look.transportFoot
                    spacing: 12
                    GlassButton {
                        font.pixelSize: Tokens.title3Regular.pixelSize
                        font.weight: Font.Medium
                        implicitHeight: 44
                        text: "Trim"
                        enabled: !VoiceMemos.busy
                        onClicked: VoiceMemos.trim(window.selected.id, window.trimFrom, window.trimTo, true)
                        ToolTip { visible: parent.hovered; text: "Keep only the part chosen" }
                    }
                    GlassButton {
                        font.pixelSize: Tokens.title3Regular.pixelSize
                        font.weight: Font.Medium
                        implicitHeight: 44
                        text: "Delete"
                        enabled: !VoiceMemos.busy && window.selected !== null && (window.trimFrom > 0 || window.trimTo < window.selected.duration)
                        tint: Look.red
                        onClicked: VoiceMemos.trim(window.selected.id, window.trimFrom, window.trimTo, false)
                        ToolTip { visible: parent.hovered; text: "Take out the part chosen" }
                    }
                    GlassButton {
                        font.pixelSize: Tokens.title3Regular.pixelSize
                        font.weight: Font.Medium
                        implicitHeight: 44
                        text: "Done"
                        onClicked: window.trimming = false
                    }
                }
                ProgressCircle {
                    visible: VoiceMemos.busy
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: wave.y + wave.height / 2 - height / 2
                    indeterminate: true
                }
                Text {
                    anchors.centerIn: parent
                    visible: window.selected === null
                    text: window.shown.length > 0 ? "No Recording Selected" : VoiceMemos.hasInput ? "Press the red button to record." : "There is no microphone to record from."
                    color: Tokens.colors.labelsTertiary
                    font.pixelSize: Tokens.title2Regular.pixelSize
                    font.weight: Font.DemiBold
                }
            }

            // ---- recording ----------------------------------------------------------------------
            RecordingView {
                visible: VoiceMemos.recording
                anchors.fill: parent
            }

            Row {
                x: Look.controlsX
                y: Look.controlsCentre - height / 2
                spacing: 14
                WindowControls {
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
            // The design system's macOS sidebar toggle (SF Symbols' sidebar.left): flat on
            // the sidebar's glass, a circle of glass on the toolbar while the sidebar is hidden.
            SidebarToggle {
                visible: !VoiceMemos.recording
                x: prefs.sidebarShown ? Look.sidebarWidth - width - 8 : 84
                y: Look.controlsCentre - height / 2
                style: prefs.sidebarShown ? GlassButton.Flat : GlassButton.Glass
                shown: prefs.sidebarShown
                shortcutText: "⌃⌥S"
                onToggleRequested: window.toggleSidebar()
            }
        }
    }

    ResizeEdges { anchors.fill: parent; thickness: Look.resizeEdge }

    Shortcut { sequences: [StandardKey.Quit]; onActivated: Qt.quit() }
    Shortcut { sequence: "Space"; enabled: !window.renaming; onActivated: VoiceMemos.recording ? (VoiceMemos.paused ? VoiceMemos.resumeRecording() : VoiceMemos.pauseRecording()) : window.togglePlay() }

    Alert {
        id: eraseAlert
        title: "Delete “" + (window.selected ? window.selected.name : "") + "” forever?"
        message: "You can’t undo this action."
        buttons: ["Cancel", "Delete"]
        defaultButton: 1
        destructiveButton: 1
        onButtonClicked: index => { if (index === 1 && window.selected) VoiceMemos.erase(window.selected.id); }
    }
    Alert {
        id: eraseAllAlert
        title: "Delete all recently deleted recordings forever?"
        message: "You can’t undo this action."
        buttons: ["Cancel", "Delete All"]
        defaultButton: 1
        destructiveButton: 1
        onButtonClicked: index => { if (index === 1) VoiceMemos.eraseAllDeleted(); }
    }
    Alert {
        id: failed
        function show(text) {
            title = text;
            open();
        }
        buttons: ["OK"]
        defaultButton: 0
    }
}
