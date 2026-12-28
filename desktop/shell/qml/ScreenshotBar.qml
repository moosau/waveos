import QtQuick
import QtQuick.Effects
import QtQuick.Templates as T
import org.kde.layershell as LayerShell
import WaveOS.Design as D
import WaveOSShell

// The screenshot toolbar (Meta+Shift+5, or Print): the screen dimmed, and near its bottom
// a bar of glass with a close button, three ways to take a picture (the entire screen, a
// window, a part of the screen), two ways to record, Options and Capture. Options opens a
// menu of where the picture goes, a timer and a few switches.
//
// It comes and goes at once, in a single frame, with no fading, as the bar and its dimming
// do on the design; only the menu fades when an entry is chosen. Escape puts away the menu
// or else the bar, and Return takes the picture. The taking is screenshot.capture(), which puts the bar away first: the whole screen at once, a window by
// the camera of the crosshair, and a part of the screen as it is
// shown here, clear in the dimming with handles at its corners and sides, to be dragged
// about, resized, or dragged out afresh beside it. While a recording runs, Capture is Stop.
//
// The kit has no such bar: its sizes are in points, measured at 2 px a point. The menu is a shell menu, the
// design system's Menu.
Window {
    id: window

    // The dimming over the whole screen, the menu bar too.
    readonly property color dim: Qt.rgba(0, 0, 0, 0.545)

    // The bar.
    readonly property int barWidth: 484
    readonly property int barHeight: 50
    readonly property int barRadius: 15
    // From the bottom of the screen to the bottom of the bar.
    readonly property int barBottom: 113
    // The buttons' highlight: the mode chosen, and the one under the pointer.
    readonly property int buttonWidth: 44
    readonly property int buttonHeight: 36
    readonly property int buttonRadius: 8
    readonly property int buttonTop: 7
    readonly property color chosenFill: Look.dark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.12)
    readonly property color hoverFill: Look.dark ? Qt.rgba(1, 1, 1, 0.20) : Qt.rgba(0, 0, 0, 0.18)
    readonly property color lineColor: Look.dark ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0, 0, 0, 0.13)
    // The bar's signs and words: black at 80 %, so they take on a little of the glass's
    // colour as WaveOS's do ((32,44,60) over (157,171,216)).
    readonly property color ink: Look.dark ? D.Tokens.colors.labelsVibrantPrimaryAlpha : Qt.rgba(0, 0, 0, 0.8)
    // Where the bar is on the screen.
    readonly property int barX: Math.round((width - barWidth) / 2)
    readonly property int barY: height - barBottom - barHeight
    // Room round the bar for its shadow, in the layer it is drawn through while the
    // menu is up.
    readonly property int barRoom: 40
    // Capture: WaveOS's own blue, darker than the menus' accent, unless an accent was chosen.
    readonly property color captureFill: D.Tokens.chosenAccent.a > 0 ? D.Tokens.colors.accent : "#0749db"

    // The menu.
    // At least as wide as on WaveOS; wider where this font's words need it.
    readonly property int menuMinimumWidth: 194
    // How far the menu's foot comes down over the bar.
    readonly property int menuOverlap: 28
    // The menu fades on the design system's control token (see its exit transition).

    property bool menuOpen: false
    // What the entry chosen does, done once the menu has gone.
    property var pending: null

    // The tooltip: what it is for, and its words.
    property Item tipFor: null
    property string tipText: ""
    property bool tipShown: false

    readonly property bool recording: screenshot.mode === 3 || screenshot.mode === 4
    // A part of the screen is to be taken or recorded: it is shown, clear in the dimming,
    // with handles to change it, as WaveOS's bar shows it. While a recording runs the bar
    // is there to stop it.
    readonly property bool choosing: (screenshot.mode === 2 || screenshot.mode === 4) && !screenshot.recording
    // The part, in this window. It starts as the part last chosen when Remember Last
    // Selection is on (and there was one), else as the middle quarter of the screen.
    property rect part: Qt.rect(0, 0, 0, 0)
    readonly property real screenX: window.screen ? window.screen.virtualX : 0
    readonly property real screenY: window.screen ? window.screen.virtualY : 0
    // The handles at its corners and the middles of its sides.
    readonly property int handleSize: 9
    // The smallest the part can be made.
    readonly property int leastPart: 8

    // The menu's entries: a heading, an entry, or a line between groups.
    readonly property var entries: {
        const list = [];
        const save = (text, key) => list.push({kind: "item", text: text, on: screenshot.saveTo === key, act: () => screenshot.saveTo = key});
        list.push({kind: "head", text: "Save to"});
        save("Desktop", "desktop");
        save("Documents", "documents");
        if (screenshot.folderName.length > 0) {
            save(screenshot.folderName, "folder");
        }
        save("Clipboard", "clipboard");
        save("Mail", "mail");
        save("Preview", "preview");
        list.push({kind: "item", text: "Other Location…", on: false, act: () => screenshot.chooseFolder()});
        list.push({kind: "line"});
        list.push({kind: "head", text: "Timer"});
        for (const seconds of [0, 5, 10]) {
            list.push({kind: "item", text: seconds === 0 ? "None" : seconds + " Seconds", on: screenshot.timer === seconds,
                       act: () => screenshot.timer = seconds});
        }
        list.push({kind: "line"});
        list.push({kind: "head", text: "Options"});
        list.push({kind: "item", text: "Show Floating Thumbnail", on: screenshot.thumbnail, act: () => screenshot.thumbnail = !screenshot.thumbnail});
        list.push({kind: "item", text: "Remember Last Selection", on: screenshot.rememberSelection,
                   act: () => screenshot.rememberSelection = !screenshot.rememberSelection});
        list.push({kind: "line"});
        list.push({kind: "head", text: "Capture"});
        list.push({kind: "item", text: "Show Mouse Pointer", on: screenshot.pointer, act: () => screenshot.pointer = !screenshot.pointer});
        return list;
    }

    visible: false
    color: "transparent"
    title: "Screenshot"

    // Over everything and across the whole screen, the only thing typing goes to while it
    // is up; a utility, so the window manager leaves its coming and going alone.
    LayerShell.Window.scope: "utility"
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorBottom | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityExclusive

    Component.onCompleted: {
        fill();
        if (screenshot.open) {
            arrive();
        }
    }

    Connections {
        target: screenshot
        function onOpenChanged() {
            if (screenshot.open) {
                window.arrive();
            } else {
                window.leave();
            }
        }
        function onOptionsRequested() {
            window.openMenu();
        }
    }

    // The menu follows menuOpen; put away other than by choosing in it, it goes at once.
    onMenuOpenChanged: {
        if (menuOpen) {
            menu.open();
        } else if (menu.visible && !menu.chose) {
            menu.swift = true;
            menu.close();
        }
    }

    function arrive() {
        menuOpen = false;
        pending = null;
        unhint(tipFor);
        placePart();
        visible = true;
        requestActivate();
        keys.forceActiveFocus();
    }
    function leave() {
        menuOpen = false;
        unhint(tipFor);
        visible = false;
    }
    function openMenu() {
        unhint(tipFor);
        menuOpen = true;
    }
    function placePart() {
        const last = screenshot.selection;
        const w = width > 0 ? width : (window.screen ? window.screen.width : 1440);
        const h = height > 0 ? height : (window.screen ? window.screen.height : 900);
        if (screenshot.rememberSelection && last.width >= leastPart && last.height >= leastPart) {
            const x = Math.max(0, Math.min(w - leastPart, last.x - screenX));
            const y = Math.max(0, Math.min(h - leastPart, last.y - screenY));
            part = Qt.rect(x, y, Math.min(last.width, w - x), Math.min(last.height, h - y));
        } else {
            part = Qt.rect(Math.round(w / 4), Math.round(h / 4), Math.round(w / 2), Math.round(h / 2));
        }
    }
    // Capture (or Record), or Stop while a recording runs.
    function go() {
        dropMenu();
        if (screenshot.recording) {
            screenshot.open = false;
            screenshot.stopRecording();
            return;
        }
        if (choosing) {
            screenshot.selection = Qt.rect(Math.round(screenX + part.x), Math.round(screenY + part.y), Math.round(part.width), Math.round(part.height));
        }
        screenshot.capture();
    }
    // The part with one or more of its edges moved: "l", "r", "t", "b" in `edges`, by
    // (dx, dy) from `from`.
    function resized(from, edges, dx, dy) {
        let left = from.x, top = from.y, right = from.x + from.width, bottom = from.y + from.height;
        if (edges.indexOf("l") >= 0) left = Math.max(0, Math.min(right - leastPart, left + dx));
        if (edges.indexOf("r") >= 0) right = Math.min(width, Math.max(left + leastPart, right + dx));
        if (edges.indexOf("t") >= 0) top = Math.max(0, Math.min(bottom - leastPart, top + dy));
        if (edges.indexOf("b") >= 0) bottom = Math.min(height, Math.max(top + leastPart, bottom + dy));
        return Qt.rect(left, top, right - left, bottom - top);
    }
    // Put away at once, as when the bar is used while the menu is up.
    function dropMenu() {
        if (!menu.chose) {
            menuOpen = false;
        }
    }
    function hint(item, text) {
        tipFor = item;
        tipText = text;
        tipShown = false;
        tipWait.restart();
    }
    function unhint(item) {
        if (item !== null && tipFor === item) {
            tipWait.stop();
            tipShown = false;
            tipFor = null;
        }
    }

    Timer {
        id: tipWait
        interval: 1000
        onTriggered: window.tipShown = true
    }

    // The keys, and a press anywhere off the bar and the menu.
    Item {
        id: keys
        anchors.fill: parent
        focus: true

        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape) {
                if (window.menuOpen) {
                    window.dropMenu();
                } else {
                    screenshot.open = false;
                }
                event.accepted = true;
            } else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && !window.menuOpen) {
                window.go();
                event.accepted = true;
            }
        }

        Rectangle {
            visible: !window.choosing
            anchors.fill: parent
            color: window.dim
        }
        // Round the part, when there is one.
        Item {
            visible: window.choosing
            anchors.fill: parent

            Rectangle { x: 0; y: 0; width: parent.width; height: window.part.y; color: window.dim }
            Rectangle { x: 0; y: window.part.y + window.part.height; width: parent.width; height: parent.height - y; color: window.dim }
            Rectangle { x: 0; y: window.part.y; width: window.part.x; height: window.part.height; color: window.dim }
            Rectangle { x: window.part.x + window.part.width; y: window.part.y; width: parent.width - x; height: window.part.height; color: window.dim }
        }
        // A press beside the bar: puts the menu away; with a part shown, inside it starts
        // moving it and outside it starts a new one, dragged out from there.
        MouseArea {
            id: field
            anchors.fill: parent
            hoverEnabled: window.choosing
            property string doing: ""
            property point from
            property rect was
            readonly property bool overPart: containsMouse && mouseX >= window.part.x && mouseX < window.part.x + window.part.width
                && mouseY >= window.part.y && mouseY < window.part.y + window.part.height
            cursorShape: !window.choosing ? Qt.ArrowCursor : doing === "move" ? Qt.ClosedHandCursor
                : overPart ? Qt.OpenHandCursor : Qt.CrossCursor
            onPressed: mouse => {
                doing = "";
                if (window.menuOpen) {
                    window.dropMenu();
                    return;
                }
                if (!window.choosing) {
                    return;
                }
                from = Qt.point(mouse.x, mouse.y);
                was = window.part;
                doing = overPart ? "move" : "new";
            }
            onPositionChanged: mouse => {
                if (!pressed || doing === "") {
                    return;
                }
                if (doing === "move") {
                    const x = Math.max(0, Math.min(window.width - was.width, was.x + mouse.x - from.x));
                    const y = Math.max(0, Math.min(window.height - was.height, was.y + mouse.y - from.y));
                    window.part = Qt.rect(x, y, was.width, was.height);
                } else {
                    const mx = Math.max(0, Math.min(window.width, mouse.x));
                    const my = Math.max(0, Math.min(window.height, mouse.y));
                    window.part = Qt.rect(Math.min(from.x, mx), Math.min(from.y, my), Math.abs(mx - from.x), Math.abs(my - from.y));
                }
            }
            onReleased: {
                // A click outside, with no drag, leaves the part as it was.
                if (doing === "new" && (window.part.width < window.leastPart || window.part.height < window.leastPart)) {
                    window.part = was;
                }
                doing = "";
            }
        }

        // The part's edge and its handles.
        Item {
            visible: window.choosing
            x: window.part.x
            y: window.part.y
            width: window.part.width
            height: window.part.height

            Rectangle {
                anchors.fill: parent
                anchors.margins: -1
                color: "transparent"
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.55)
            }
            Repeater {
                // Where each handle is, as a share of the part's width and height, and the
                // edges it moves.
                model: [[0, 0, "lt"], [0.5, 0, "t"], [1, 0, "rt"], [1, 0.5, "r"], [1, 1, "rb"], [0.5, 1, "b"], [0, 1, "lb"], [0, 0.5, "l"]]

                Item {
                    required property var modelData
                    x: Math.round(modelData[0] * window.part.width) - width / 2
                    y: Math.round(modelData[1] * window.part.height) - height / 2
                    width: 21
                    height: 21

                    Rectangle {
                        anchors.centerIn: parent
                        width: window.handleSize
                        height: window.handleSize
                        radius: width / 2
                        color: "white"
                        border.width: 0.5
                        border.color: Qt.rgba(0, 0, 0, 0.35)
                        antialiasing: true
                    }
                    MouseArea {
                        anchors.fill: parent
                        property point from
                        property rect was
                        cursorShape: modelData[2] === "lt" || modelData[2] === "rb" ? Qt.SizeFDiagCursor
                            : modelData[2] === "rt" || modelData[2] === "lb" ? Qt.SizeBDiagCursor
                            : modelData[2] === "l" || modelData[2] === "r" ? Qt.SizeHorCursor : Qt.SizeVerCursor
                        onPressed: mouse => {
                            if (window.menuOpen) {
                                window.dropMenu();
                            }
                            const at = mapToItem(keys, mouse.x, mouse.y);
                            from = Qt.point(at.x, at.y);
                            was = window.part;
                        }
                        onPositionChanged: mouse => {
                            const at = mapToItem(keys, mouse.x, mouse.y);
                            window.part = window.resized(was, modelData[2], at.x - from.x, at.y - from.y);
                        }
                    }
                }
            }
        }
    }

    // A rounded frame, the shape of a screen or a window.
    component Frame: Rectangle {
        width: 28
        height: 22
        radius: 4
        color: "transparent"
        border.width: 2
        border.color: Look.dark ? D.Tokens.colors.labelsVibrantPrimaryAlpha : Qt.rgba(0, 0, 0, 0.8)
        antialiasing: true
    }

    // The frame drawn in dashes: a part of the screen.
    component Dashed: Item {
        width: 28
        height: 22

        Repeater {
            // The pieces of the frame that are drawn: the corners, two dashes along the
            // top and bottom and one down each side.
            model: [[0, 0, 6, 6], [22, 0, 6, 6], [0, 16, 6, 6], [22, 16, 6, 6], [8, 0, 5, 22], [15, 0, 5, 22], [0, 8, 28, 6]]
            delegate: Item {
                required property var modelData
                x: modelData[0]
                y: modelData[1]
                width: modelData[2]
                height: modelData[3]
                clip: true

                Frame {
                    x: -parent.x
                    y: -parent.y
                }
            }
        }
    }

    // The dot that marks a way of recording.
    component RecordDot: Rectangle {
        x: 15
        y: 9
        width: 9
        height: 9
        radius: width / 2
        color: Look.dark ? D.Tokens.colors.labelsVibrantPrimaryAlpha : Qt.rgba(0, 0, 0, 0.8)
        antialiasing: true
    }

    // A way of taking: its highlight, its sign, and the tooltip after a while.
    component ModeButton: Item {
        id: button
        // Inline components do not see the window's ids; it is handed in.
        required property var host
        property int mode: 0
        property string tip: ""
        default property alias sign: holder.data

        y: host.buttonTop
        width: host.buttonWidth
        height: host.buttonHeight

        D.SquircleRect {
            anchors.fill: parent
            radius: button.host.buttonRadius
            color: area.containsMouse ? button.host.hoverFill : screenshot.mode === button.mode ? button.host.chosenFill : "transparent"
        }
        Item {
            id: holder
            anchors.centerIn: parent
            width: 28
            height: 22
        }
        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            onContainsMouseChanged: containsMouse ? button.host.hint(button, button.tip) : button.host.unhint(button)
            onPressed: button.host.unhint(button)
            onClicked: {
                button.host.dropMenu();
                screenshot.mode = button.mode;
            }
        }
    }

    component Divider: Rectangle {
        y: 14
        width: 1
        height: 22
        color: Look.dark ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0, 0, 0, 0.13)
    }

    // The bar, in a room as large as its shadow. While the menu is up that room is drawn
    // through a layer with the menu's shape cut out, so the bar does not show sharp under
    // the menu; the menu shows it blurred instead, as WaveOS does.
    Item {
        id: barArea
        x: window.barX - window.barRoom
        y: window.barY - window.barRoom
        width: window.barWidth + 2 * window.barRoom
        height: window.barHeight + 2 * window.barRoom
        layer.enabled: menu.visible
        layer.effect: MultiEffect {
            maskEnabled: true
            maskInverted: true
            maskSource: barHole
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
        }

        Item {
            id: bar
            x: window.barRoom
            y: window.barRoom
            width: window.barWidth
            height: window.barHeight

            Glass {
                anchors.fill: parent
                radius: window.barRadius
            }
            // Everything on the glass: what the menu shows blurred when it lies over it.
            Item {
                id: barContent
                anchors.fill: parent
                // The bar takes its presses, so that they do not reach the dimming.
                MouseArea {
                    anchors.fill: parent
                    onPressed: window.dropMenu()
                }

                // Close: a dark disc with a light cross.
                Item {
                    id: closeButton
                    x: 22 - width / 2
                    y: (window.barHeight - height) / 2
                    width: 28
                    height: 28

                    Rectangle {
                        anchors.centerIn: parent
                        width: 16
                        height: 16
                        radius: 8
                        color: window.ink
                        antialiasing: true

                        Repeater {
                            model: [45, -45]
                            Rectangle {
                                required property int modelData
                                anchors.centerIn: parent
                                width: 7.5
                                height: 1.75
                                radius: height / 2
                                rotation: modelData
                                color: Look.dark ? "#1c1c1e" : "#ffffff"
                                antialiasing: true
                            }
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        onContainsMouseChanged: containsMouse ? window.hint(closeButton, "Close") : window.unhint(closeButton)
                        onClicked: screenshot.open = false
                    }
                }

                ModeButton {
                    host: window
                    x: 42
                    mode: 0
                    tip: "Capture Entire Screen"

                    Frame {}
                    // The menu bar along its top and the Dock along its foot.
                    Rectangle { x: 2; y: 4; width: 24; height: 1.5; color: window.ink }
                    Rectangle { x: 5; y: 14; width: 18; height: 4; radius: 1; color: window.ink }
                }
                ModeButton {
                    host: window
                    x: 90
                    mode: 1
                    tip: "Capture Selected Window"

                    Frame {}
                    // A window's three buttons, at its top left.
                    Repeater {
                        model: 3
                        Rectangle {
                            required property int index
                            x: 4 + 3.5 * index
                            y: 3.75
                            width: 2
                            height: 2
                            radius: 1
                            color: window.ink
                            antialiasing: true
                        }
                    }
                }
                ModeButton {
                    host: window
                    x: 138
                    mode: 2
                    tip: "Capture Selected Portion"

                    Dashed {}
                }

                Divider { x: 190 }

                ModeButton {
                    host: window
                    x: 204
                    mode: 3
                    tip: "Record Entire Screen"

                    Frame {}
                    RecordDot {}
                }
                ModeButton {
                    host: window
                    x: 252
                    mode: 4
                    tip: "Record Selected Portion"

                    Dashed {}
                    RecordDot {}
                }

                Divider { x: 309 }

                // Options, which opens the menu.
                Item {
                    id: options
                    x: 317
                    y: window.buttonTop
                    width: 77
                    height: window.buttonHeight

                    D.SquircleRect {
                        anchors.fill: parent
                        radius: window.buttonRadius
                        color: optionsArea.containsMouse || window.menuOpen ? window.hoverFill : "transparent"
                    }
                    Text {
                        id: optionsText
                        x: 9
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Options"
                        color: window.ink
                        font: D.Tokens.bodyRegular
                    }
                    // A chevron pointing down.
                    Item {
                        x: optionsText.x + optionsText.implicitWidth + 6.5
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.verticalCenterOffset: 1
                        width: 7
                        height: 4.5

                        Rectangle {
                            x: 2 - width / 2
                            y: 2.1 - height / 2
                            width: 5
                            height: 1.5
                            radius: height / 2
                            rotation: 47
                            color: window.ink
                            antialiasing: true
                        }
                        Rectangle {
                            x: 5 - width / 2
                            y: 2.1 - height / 2
                            width: 5
                            height: 1.5
                            radius: height / 2
                            rotation: -47
                            color: window.ink
                            antialiasing: true
                        }
                    }
                    MouseArea {
                        id: optionsArea
                        anchors.fill: parent
                        hoverEnabled: true
                        onPressed: {
                            if (window.menuOpen) {
                                window.dropMenu();
                            } else {
                                window.openMenu();
                            }
                        }
                    }
                }

                // Capture, or Record when a way of recording is chosen. Not the design's
                // push button: WaveOS's here is 36 high with corners of 11, its own blue.
                D.SquircleRect {
                    x: 398
                    y: window.buttonTop
                    width: 78
                    height: window.buttonHeight
                    radius: 11
                    color: captureArea.pressed ? Qt.darker(window.captureFill, 1.15) : window.captureFill
                    antialiasing: true

                    Text {
                        anchors.centerIn: parent
                        text: screenshot.recording ? "Stop" : window.recording ? "Record" : "Capture"
                        color: D.Tokens.colors.labelsWhite
                        font: D.Tokens.bodyRegular
                    }
                    D.ActionArea {
                        label: screenshot.recording ? qsTr("Stop") : window.recording ? qsTr("Record") : qsTr("Capture")
                        id: captureArea
                        onClicked: window.go()
                    }
                }
            }
        }
    }

    // The menu's shape, where the bar is not drawn.
    Item {
        id: barHole
        visible: false
        layer.enabled: true
        width: barArea.width
        height: barArea.height

        D.SquircleRect {
            x: menu.x - barArea.x
            y: menu.y - barArea.y
            width: menu.width
            height: menu.height
            radius: menu.look.radius
            opacity: menu.opacity
            color: "black"
        }
    }
    // What is on the bar as a picture, without the bar's glass, for the menu to blur:
    // through the menu the Capture button is a soft glow, and the bar has no edge.
    ShaderEffectSource {
        id: barPicture
        visible: false
        width: bar.width
        height: bar.height
        sourceItem: menu.visible ? barContent : null
    }

    // The tooltip of the button under the pointer.
    D.SquircleRect {
        visible: window.tipShown && window.tipFor !== null
        x: window.tipFor !== null ? Math.round(window.barX + window.tipFor.x + window.tipFor.width / 2 - width / 2) : 0
        y: window.barY - 12 - height
        width: tipLabel.implicitWidth + 24
        height: 18
        radius: 4
        color: Look.dark ? Qt.rgba(0.2, 0.2, 0.2, 0.85) : Qt.rgba(1, 1, 1, 0.28)

        Text {
            id: tipLabel
            anchors.centerIn: parent
            text: window.tipText
            color: Look.dark ? Qt.rgba(1, 1, 1, 0.75) : Qt.rgba(0, 0, 0, 0.6)
            font: D.Tokens.calloutRegular
        }
    }

    // The menu of Options: above the button, its foot down over the bar. A shell menu in
    // this window, on the shell's glass with the bar seen blurred through it, and whiter.
    // A press beside it is the window's to see, so it does not close on one itself.
    DropMenu {
        id: menu

        popupType: T.Popup.Item
        roomLeft: 0
        roomRight: 0
        roomTop: 0
        roomBottom: 0
        x: window.barX + options.x - 1
        y: window.barY + window.menuOverlap - height
        implicitWidth: Math.max(window.menuMinimumWidth, widestItem + leftPadding + rightPadding)
        hasCheckColumn: true
        closePolicy: T.Popup.CloseOnEscape

        onAboutToHide: window.menuOpen = false
        onClosed: {
            keys.forceActiveFocus();
            const act = window.pending;
            window.pending = null;
            if (act) {
                act();
            }
        }

        // It fades as the design's does, more quickly than the menu bar's menus, on the
        // design system's control token.
        exit: Transition {
            SequentialAnimation {
                PauseAnimation {
                    duration: menu.chose && !menu.hasty ? 2 * Look.menuBlinkTime : 0
                }
                NumberAnimation {
                    property: "opacity"
                    to: 0
                    duration: menu.hasty ? 0 : D.Motion.control
                    easing.type: D.Motion.outCubic
                }
            }
        }

        background: Item {
            // What of the bar is under the menu, blurred, and cut to the menu's shape.
            Item {
                anchors.fill: parent
                layer.enabled: true
                layer.effect: MultiEffect {
                    maskEnabled: true
                    maskSource: menuShape
                    maskThresholdMin: 0.5
                    maskSpreadAtMin: 1.0
                }

                MultiEffect {
                    x: window.barX - menu.x
                    y: window.barY - menu.y
                    width: bar.width
                    height: bar.height
                    source: barPicture
                    // Room round it for the blur to spread into, so it has no hard edge.
                    autoPaddingEnabled: true
                    blurEnabled: true
                    blur: 1.0
                    blurMax: 32
                }
            }
            Item {
                id: menuShape
                visible: false
                layer.enabled: true
                width: menu.width
                height: menu.height

                D.SquircleRect {
                    anchors.fill: parent
                    radius: menu.look.radius
                    color: "black"
                }
            }
            Glass {
                anchors.fill: parent
                radius: menu.look.radius
            }
            // The menu here is lighter than WaveOS's glass: over the same dimmed blue it is
            // (168,186,224) where the glass alone gives (134,149,179), about white at 30 %.
            D.SquircleRect {
                visible: !Look.dark
                anchors.fill: parent
                radius: menu.look.radius
                color: Qt.rgba(1, 1, 1, 0.3)
            }
            // Presses on the menu stop here, and do not reach the dimming.
            MouseArea {
                anchors.fill: parent
            }
        }
    }

    // Puts the entries into the menu, afresh whenever they change. Made with the menu content as
    // their parent, so the JavaScript engine never collects one the menu still shows.
    function fill() {
        while (menu.count > 0) {
            menu.removeItem(menu.itemAt(0));
        }
        for (const entry of entries) {
            if (entry.kind === "head") {
                menu.addItem(head.createObject(menu.contentItem, { text: entry.text }));
            } else if (entry.kind === "line") {
                menu.addItem(line.createObject(menu.contentItem));
            } else {
                const act = entry.act;
                menu.addItem(choice.createObject(menu.contentItem, { text: entry.text, checked: entry.on, act: act }));
            }
        }
    }
    onEntriesChanged: fill()

    Component {
        id: head
        DropMenuHeader {
            ticks: true
        }
    }
    Component {
        id: line
        DropMenuSeparator {}
    }
    Component {
        id: choice
        DropMenuItem {
            // What choosing it does, once the menu has gone.
            property var act: null
            onTriggered: window.pending = act
        }
    }
}