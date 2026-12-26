import QtQuick
import QtQuick.Effects
import org.kde.layershell as LayerShell
import WaveOS.Design as D
import WaveOSShell

// Control Center, opened from its sign in the menu bar. As in WaveOS there is no panel:
// separate tiles of glass lie over the desktop on a grid of four columns. Only what the
// machine can really do is here: Wi-Fi (or the cable), Bluetooth, what is playing, Focus
// (Do Not Disturb), the screen and the sound, the look, the design, the power mode,
// locking, sleeping and shutting down, and the other controls WaveOS has
// something for. Controls of the design that WaveOS has nothing for
// are left out; their places close up.
//
// A module with more to it (Wi-Fi, Bluetooth, Display, Sound, Focus) opens out when its
// name is pressed, as WaveOS's do: the tiles give way to a panel with its switch, its list
// and the way to its Settings (ControlDetail.qml).
//
// Which controls there are and in what order is the account's (ControlLayout, kept in
// ~/.config/waveos/controlcenter.json): each is laid into the grid in turn, in the first
// place it fits, as WaveOS lays its own. Edit Controls opens the edit mode, where a badge
// on each tile takes it away, the tiles are dragged into another order, a handle at a
// tile's corner makes it another of the sizes it comes in, and a panel to their left
// (ControlGallery.qml) holds every control there is, to drag in or click.
//
// The window covers the screen under the menu bar and is clear but for the tiles, so a
// press anywhere outside them closes Control Center, and no shadow is cut off.
Window {
    id: center

    property bool shown: false

    // The edit mode is open.
    property bool editing: false
    // While editing, the order being made, kept only when the edit mode is left, and the
    // sizes controls were made.
    property var working: []
    property var workingSizes: ({})
    // The module opened out in place of the tiles ("network", "bluetooth", "display",
    // "sound", "focus"), or "".
    property string detail: ""
    // The module last opened out, kept while its panel fades away.
    property string shownDetail: ""
    onDetailChanged: {
        if (detail !== "") {
            shownDetail = detail;
        }
    }

    // A network in the Wi-Fi list wants its password, or one not in the list was asked
    // for: the menu bar asks (JoinDialog.qml).
    signal passwordWanted(string name)
    signal otherWanted()

    // A control being dragged, into the grid from the panel or about inside it: which, the
    // order the grid shows meanwhile, where the pointer is in the window and where on the
    // control it took hold.
    property string dragId: ""
    property bool dragFromPanel: false
    property var dragOrder: []
    property point dragPoint: Qt.point(0, 0)
    property point dragGrab: Qt.point(0, 0)
    // The control last moved out of the way, while the pointer is still over it: it is not
    // moved again until the pointer leaves it, so two controls of different sizes do not
    // keep changing places.
    property string dragPassed: ""

    width: Screen.width
    height: Screen.height
    visible: false
    color: "transparent"
    title: "Control Center"

    // A scope the window manager takes for a utility, not an ordinary window: it then
    // leaves the window's coming and going alone, which the tiles animate themselves.
    LayerShell.Window.scope: "utility"
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorBottom
        | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
    // The menu bar keeps its own height clear, so this window starts under it. It takes
    // the keyboard only while editing (for the search field, and Escape) or while a module
    // is opened out (for Escape).
    LayerShell.Window.keyboardInteractivity: center.editing || center.detail !== "" ? LayerShell.Window.KeyboardInteractivityExclusive
                                                                                     : LayerShell.Window.KeyboardInteractivityNone
    LayerShell.Window.exclusionZone: 0

    function open() { shown = true }
    function close() { shown = false }
    function toggle() { shown = !shown }
    function openDetail(kind) {
        if (!center.editing) {
            center.detail = kind;
        }
    }
    function closeDetail() { center.detail = "" }
    // Settings, at a pane, with Control Center put away first.
    function openSettings(pane) {
        center.close();
        machine.openSettings(pane);
    }

    // The tiles fade in where they lie, as the design's do, and are gone at once when it is
    // put away (Look.controlAppearTime). The window is there only while they are.
    onShownChanged: {
        if (shown) {
            leave.stop();
            if (!center.visible) {
                body.opacity = 0;
            }
            center.visible = true;
            appear.restart();
            // What may have changed while it was closed, read again: Bluetooth often while
            // it is open, the night light and keyboard, and the outputs for Sound.
            bluetooth.active = true;
            systemControls.refresh();
            machine.readOutputs();
        } else {
            center.detail = "";
            bluetooth.active = false;
            center.finishEditing();
            appear.stop();
            leave.restart();
        }
    }
    NumberAnimation {
        id: appear
        target: body
        property: "opacity"
        to: 1
        duration: D.Motion.spatial
        easing.type: D.Motion.outCubic
    }
    SequentialAnimation {
        id: leave
        NumberAnimation {
            target: body
            property: "opacity"
            to: 0
            duration: D.Motion.instant
            easing.type: D.Motion.outCubic
        }
        ScriptAction {
            script: center.visible = false
        }
    }

    // There is a battery or a choice of power modes to show.
    readonly property bool powerShown: battery.profiles.length > 0 || battery.present

    // Every control there is, in the order the edit panel lists them: the sizes it comes in
    // as "<columns>x<rows>" of the grid, its own size first (the design's: a toggle two across
    // that can be made round, an action round that can be made two across, Start Screen
    // Saver two by two), the category the panel files it under, as the design names them,
    // and what draws it.
    readonly property var catalog: ({
        "network": { sizes: ["2x1", "1x1"], category: "Connectivity", component: networkControl },
        "bluetooth": { sizes: ["2x1", "1x1"], category: "Connectivity", component: bluetoothControl },
        "playing": { sizes: ["2x2"], category: "Now Playing", component: playingControl },
        "focus": { sizes: ["2x1", "1x1"], category: "Focus", component: focusControl },
        "appearance": { sizes: ["1x1", "2x1"], category: "Display & Brightness", component: actionControl },
        "nightshift": { sizes: ["1x1", "2x1"], category: "Display & Brightness", component: actionControl },
        "display": { sizes: ["4x1"], category: "Display & Brightness", component: displayControl },
        "keyboardlight": { sizes: ["4x1"], category: "Keyboard Brightness", component: keyboardLightControl },
        "sound": { sizes: ["4x1"], category: "Sound", component: soundControl },
        "battery": { sizes: ["2x1", "1x1"], category: "Battery", component: batteryControl },
        "screenshot": { sizes: ["1x1", "2x1"], category: "Screenshot", component: actionControl },
        "lock": { sizes: ["1x1", "2x1"], category: "Lock Screen", component: actionControl },
        "screensaver": { sizes: ["2x2", "2x1", "1x1"], category: "Lock Screen", component: actionControl },
        "loginwindow": { sizes: ["1x1", "2x1"], category: "Fast User Switching", component: actionControl },
        "invert": { sizes: ["1x1", "2x1"], category: "Accessibility Shortcuts", component: actionControl },
        "zoom": { sizes: ["1x1", "2x1"], category: "Accessibility Shortcuts", component: actionControl },
        "desktop": { sizes: ["1x1", "2x1"], category: "Desktop & Files", component: actionControl },
        "overview": { sizes: ["1x1", "2x1"], category: "Desktop & Files", component: actionControl },
        "input": { sizes: ["2x1", "1x1"], category: "Keyboards", component: inputControl },
        "sleep": { sizes: ["1x1", "2x1"], category: "Sleep & Shut Down", component: actionControl },
        "restart": { sizes: ["1x1", "2x1"], category: "Sleep & Shut Down", component: actionControl },
        "power": { sizes: ["1x1", "2x1"], category: "Sleep & Shut Down", component: actionControl },
        "logout": { sizes: ["1x1", "2x1"], category: "Sleep & Shut Down", component: actionControl }
    })
    readonly property var allControls: Object.keys(catalog)

    // What a control is called: under its picture in the edit panel, and as its name on
    // the tile when it is two across.
    function controlName(id) {
        switch (id) {
        case "network": return network.wifiPresent ? "Wi-Fi" : network.wired ? "Ethernet" : "Network";
        case "bluetooth": return "Bluetooth";
        case "battery": return battery.profiles.length > 0 ? "Power Mode" : "Battery";
        case "playing": return "Now Playing";
        case "focus": return "Focus";
        case "appearance": return "Dark Mode";
        case "nightshift": return "Night Shift";
        case "display": return "Display";
        case "keyboardlight": return "Keyboard Brightness";
        case "lock": return "Lock Screen";
        case "screensaver": return "Start Screen Saver";
        case "loginwindow": return "Login Window";
        case "screenshot": return "Screenshot";
        case "invert": return "Invert Colors";
        case "zoom": return "Zoom";
        case "desktop": return "Show Desktop";
        case "overview": return "Overview";
        case "input": return "Input Source";
        case "sleep": return "Sleep";
        case "restart": return "Restart";
        case "power": return "Shut Down";
        case "logout": return "Log Out";
        case "sound": return "Sound";
        }
        return id;
    }

    // Whether the machine can do what a control does: the power mode needs a battery or
    // modes to choose from, Display a screen whose brightness can be set, Night Shift
    // KWin's night light, Keyboard Brightness a lit keyboard, the login window a display
    // manager to show it. Bluetooth stays where there is no adapter, saying it is not
    // available, as WaveOS's does.
    function available(id) {
        if (catalog[id] === undefined) {
            return false;
        }
        switch (id) {
        case "battery": return center.powerShown;
        case "display": return brightness.available;
        case "nightshift": return systemControls.nightShiftAvailable;
        case "keyboardlight": return systemControls.keyboardLightAvailable;
        case "loginwindow": return systemControls.loginWindowAvailable;
        }
        return true;
    }

    ControlLayout {
        id: controlLayout
    }

    // What Control Center shows until the account changes it: the design's own, as it lays them,
    // with what WaveOS has nothing for left out. Laid in turn these come out as Wi-Fi and Bluetooth at the
    // left with what is playing at the right, Dark Mode, Screenshot and Focus under them,
    // then Display and Sound.
    readonly property var defaultControls: ["network", "playing", "bluetooth", "appearance", "screenshot", "focus", "display", "sound"]
    // What WaveOS showed before, which a layout saved unchanged from it is taken to be: it
    // gives way to the new one, as if never changed.
    readonly property var formerDefaults: [
        ["network", "playing", "battery", "appearance", "lock", "sleep", "power", "display", "sound"],
        ["network", "playing", "appearance", "lock", "sleep", "power", "restart", "logout", "display", "sound"]
    ]
    readonly property bool layoutOwn: controlLayout.placed
        && !formerDefaults.some(former => JSON.stringify(former) === JSON.stringify(controlLayout.controls))
    // The controls in use, in order, and the sizes made other than their own.
    readonly property var controls: layoutOwn ? controlLayout.controls : defaultControls
    readonly property var sizes: layoutOwn ? controlLayout.sizes : ({})
    // The order the grid shows: what is in use, what is being made, or that with a control
    // being dragged put where it would go.
    readonly property var order: center.dragId !== "" ? center.dragOrder : center.editing ? center.working : center.controls

    // A control's size in the grid's units, {w, h}: the one it was made, while editing the
    // one being made, or its own.
    function sizeOf(id) {
        const entry = center.catalog[id];
        if (entry === undefined) {
            return { w: 1, h: 1 };
        }
        const made = (center.editing ? center.workingSizes : center.sizes)[id];
        const size = made !== undefined && entry.sizes.indexOf(made) >= 0 ? made : entry.sizes[0];
        return { w: parseInt(size.split("x")[0]), h: parseInt(size.split("x")[1]) };
    }

    // Lays `ids` into the grid of four columns, each in the first place it fits, row by
    // row: where each comes, in units.
    function pack(ids) {
        const taken = [];
        const out = [];
        function fits(row, column, w, h) {
            for (let y = row; y < row + h; ++y) {
                for (let x = column; x < column + w; ++x) {
                    if (taken[y] && taken[y][x]) {
                        return false;
                    }
                }
            }
            return true;
        }
        for (const id of ids) {
            if (!center.available(id)) {
                continue;
            }
            const size = center.sizeOf(id);
            let placed = false;
            for (let row = 0; !placed; ++row) {
                for (let column = 0; column + size.w <= 4 && !placed; ++column) {
                    if (fits(row, column, size.w, size.h)) {
                        for (let y = row; y < row + size.h; ++y) {
                            taken[y] = taken[y] || [false, false, false, false];
                            for (let x = column; x < column + size.w; ++x) {
                                taken[y][x] = true;
                            }
                        }
                        out.push({ id: id, column: column, row: row, w: size.w, h: size.h });
                        placed = true;
                    }
                }
            }
        }
        return out;
    }
    readonly property var placement: pack(order)
    // How many rows the controls take.
    readonly property int rows: {
        let most = 0;
        for (const place of placement) {
            most = Math.max(most, place.row + place.h);
        }
        return most;
    }
    // How many rows the grid shows: while editing, empty ones to drop into under the last.
    readonly property int shownRows: editing ? rows + Look.controlEditSpareRows : rows
    function placeOf(id) {
        for (const place of placement) {
            if (place.id === id) {
                return place;
            }
        }
        return null;
    }
    // The empty places in the grid while editing: every cell no control covers, the one
    // being dragged leaving its place empty.
    readonly property var spares: {
        if (!editing) {
            return [];
        }
        const out = [];
        for (let row = 0; row < shownRows; ++row) {
            for (let column = 0; column < 4; ++column) {
                let covered = false;
                for (const place of placement) {
                    if (place.id !== center.dragId && row >= place.row && row < place.row + place.h
                            && column >= place.column && column < place.column + place.w) {
                        covered = true;
                    }
                }
                if (!covered) {
                    out.push({ column: column, row: row });
                }
            }
        }
        return out;
    }

    function startEditing() {
        center.detail = "";
        center.working = center.controls.slice();
        center.workingSizes = Object.assign({}, center.sizes);
        center.editing = true;
    }
    // Leaves the edit mode, keeping what was made if it differs from before.
    function finishEditing() {
        if (!center.editing) {
            return;
        }
        center.cancelDrag();
        const made = center.working.filter(id => center.catalog[id] !== undefined);
        const before = center.controls.filter(id => center.catalog[id] !== undefined);
        // Only the sizes of controls made other than their own are kept.
        const sizes = {};
        for (const id of made) {
            const size = center.workingSizes[id];
            if (size !== undefined && size !== center.catalog[id].sizes[0] && center.catalog[id].sizes.indexOf(size) >= 0) {
                sizes[id] = size;
            }
        }
        if (JSON.stringify(made) !== JSON.stringify(before) || JSON.stringify(sizes) !== JSON.stringify(center.sizes)) {
            controlLayout.save(made, sizes);
        }
        center.editing = false;
    }
    // Makes a control, while editing, the one of the sizes it comes in nearest `w` by `h`
    // units: what its corner was dragged to.
    function resizeControl(id, w, h) {
        const entry = center.catalog[id];
        let best = entry.sizes[0];
        let distance = Infinity;
        for (const size of entry.sizes) {
            const d = Math.abs(parseInt(size.split("x")[0]) - w) + Math.abs(parseInt(size.split("x")[1]) - h);
            if (d < distance) {
                distance = d;
                best = size;
            }
        }
        const now = center.workingSizes[id] !== undefined ? center.workingSizes[id] : entry.sizes[0];
        if (now === best) {
            return;
        }
        const sizes = Object.assign({}, center.workingSizes);
        sizes[id] = best;
        center.workingSizes = sizes;
    }
    function isPlaced(id) {
        return center.working.indexOf(id) >= 0;
    }
    function removeControl(id) {
        center.working = center.working.filter(other => other !== id);
    }
    // Clicked in the panel: the control goes at the end.
    function addControl(id) {
        if (!center.isPlaced(id)) {
            center.working = center.working.concat([id]);
        }
    }

    // A drag, from the panel (fromPanel) or of a tile in the grid. `point` is in the
    // window, `grab` where on the control it was taken, from its corner.
    function beginDrag(id, fromPanel, point, grab) {
        center.dragFromPanel = fromPanel;
        center.dragOrder = fromPanel ? center.working.filter(other => other !== id) : center.working.slice();
        center.dragGrab = grab;
        center.dragPoint = point;
        center.dragPassed = "";
        center.dragId = id;
    }
    // Whether a point in the grid's own terms is over the grid, its empty rows included.
    function overGrid(p) {
        return p.x >= -Look.controlGap && p.x <= body.width + Look.controlGap
            && p.y >= -Look.controlGap && p.y <= (center.rows + Look.controlEditSpareRows) * (Look.controlUnit + Look.controlGap);
    }
    function moveDrag(point) {
        if (center.dragId === "") {
            return;
        }
        center.dragPoint = point;
        const id = center.dragId;
        const p = body.mapFromItem(null, point.x, point.y);
        let order = center.dragOrder.slice();
        if (!center.overGrid(p)) {
            // Away from the grid, one from the panel is not in it; one of the grid's goes
            // back where it was.
            center.dragPassed = "";
            center.dragOrder = center.dragFromPanel ? center.working.filter(other => other !== id) : center.working.slice();
            return;
        }
        if (order.indexOf(id) < 0) {
            order.push(id);
        }
        const step = Look.controlUnit + Look.controlGap;
        const places = center.pack(order);
        let over = "";
        for (const place of places) {
            if (place.id !== id && p.x >= place.column * step && p.x < place.column * step + place.w * step
                    && p.y >= place.row * step && p.y < place.row * step + place.h * step) {
                over = place.id;
            }
        }
        if (over === "") {
            // Past every control: it goes last.
            let below = true;
            for (const place of places) {
                if (place.id !== id && p.y < (place.row + place.h) * step) {
                    below = false;
                }
            }
            if (below) {
                order = order.filter(other => other !== id);
                order.push(id);
            }
            center.dragPassed = "";
        } else if (over !== center.dragPassed) {
            // It takes the place of the control under the pointer, which moves on.
            const at = order.indexOf(over);
            order = order.filter(other => other !== id);
            order.splice(at, 0, id);
            center.dragPassed = over;
        }
        center.dragOrder = order;
    }
    function endDrag(point) {
        if (center.dragId === "") {
            return;
        }
        center.moveDrag(point);
        const p = body.mapFromItem(null, point.x, point.y);
        const onPanel = gallery.contains(gallery.mapFromItem(null, point.x, point.y));
        if (center.overGrid(p)) {
            center.working = center.dragOrder.filter(id => id !== "");
        } else if (!center.dragFromPanel && onPanel) {
            // A tile let go over the panel is taken away, as WaveOS's is.
            center.removeControl(center.dragId);
        }
        center.dragId = "";
        center.dragPassed = "";
    }
    function cancelDrag() {
        center.dragId = "";
        center.dragPassed = "";
    }

    // How an action looks on its tile: its sign, whether it is on, and its second line
    // when two across.
    function glyphOf(kind) {
        switch (kind) {
        case "loginwindow": return "person";
        case "zoom": return "zoom-in";
        }
        return kind;
    }
    function isOn(kind) {
        switch (kind) {
        case "appearance": return appearance.dark;
        case "nightshift": return systemControls.nightShift;
        case "invert": return systemControls.inverted;
        case "zoom": return systemControls.zoomed;
        }
        return false;
    }
    function stateOf(kind) {
        switch (kind) {
        case "appearance":
        case "nightshift":
        case "invert":
        case "zoom":
            return center.isOn(kind) ? "On" : "Off";
        }
        return "";
    }

    // What an action does when pressed. Those that switch something stay open; the rest
    // put Control Center away first.
    function act(kind) {
        switch (kind) {
        case "appearance":
            appearance.dark = !appearance.dark;
            return;
        case "nightshift":
            systemControls.setNightShift(!systemControls.nightShift);
            return;
        case "invert":
            systemControls.setInverted(!systemControls.inverted);
            return;
        case "zoom":
            systemControls.setZoomed(!systemControls.zoomed);
            return;
        }
        center.close();
        switch (kind) {
        case "lock": machine.lock(); break;
        case "sleep": machine.sleep(); break;
        case "power": machine.shutDown(); break;
        case "restart": machine.restart(); break;
        case "logout": machine.logOut(); break;
        case "screenshot": screenshot.open = true; break;
        case "screensaver": ShellState.screenSaverWanted(); break;
        case "loginwindow": systemControls.loginWindow(); break;
        case "desktop": systemControls.showDesktop(); break;
        case "overview": systemControls.overview(); break;
        }
    }

    // One of the three signs under what is playing.
    component PlaySign: Item {
        id: sign
        property string kind: ""
        property int size: Look.controlSkipSign
        // How faint it is with nothing to play: measured on the design, play comes out 165 and the skips 94 where the tile is 31.
        property real idle: Look.controlSkipIdle
        signal tapped

        width: 40
        height: 40
        opacity: nowPlaying.available ? 1 : sign.idle

        ControlGlyph {
            anchors.centerIn: parent
            kind: sign.kind
            size: sign.size
            ink: Look.controlColors.labelsVibrantPrimaryAlpha
            scale: press.pressed ? 0.86 : 1
            Behavior on scale {
                NumberAnimation {
                    duration: press.pressed ? D.Motion.instant : D.Motion.control
                    easing.type: D.Motion.outCubic
                }
            }
        }
        MouseArea {
            id: press
            anchors.fill: parent
            enabled: nowPlaying.available
            onClicked: sign.tapped()
        }
    }

    // The badge that takes a tile away while editing: a light disc with a bar.
    component RemoveBadge: Item {
        id: badge
        signal tapped
        width: Look.controlEditBadge
        height: Look.controlEditBadge

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: Look.controlEditBadgeFill
            scale: badgePress.pressed ? 0.9 : 1
            Behavior on scale {
                NumberAnimation {
                    duration: badgePress.pressed ? D.Motion.instant : D.Motion.control
                    easing.type: D.Motion.outCubic
                }
            }
        }
        Rectangle {
            anchors.centerIn: parent
            width: Look.controlEditBadgeBar
            height: 2
            radius: 1
            color: Look.controlEditBadgeInk
        }
        MouseArea {
            id: badgePress
            anchors.fill: parent
            anchors.margins: -4
            onClicked: badge.tapped()
        }
    }

    // A slider tile, as Display and Sound are on the design: its name at the top left, a
    // thin track with no knob, the part up to its value filled, and a sign at each end.
    // Pressing the name opens the module out (opened), where it has more to show.
    component LevelTile: ControlTile {
        id: level
        property string label: ""
        property string lowGlyph: ""
        property string highGlyph: ""
        property int lowSign: Look.controlDisplayLowSign
        property int highSign: Look.controlDisplayHighSign
        property real lowX: Look.controlDisplayLowX
        property real highX: Look.controlDisplayHighX
        property real trackStart: Look.controlDisplayTrackStart
        property real trackEnd: Look.controlDisplayTrackEnd
        // What the machine says it is, 0 to 1.
        property real value: 0
        property bool opens: false
        // What the track shows: the value, or while dragged, where the pointer is, so it
        // does not wait on the machine.
        property real shown: value
        signal moved(real value)
        signal lowTapped

        width: Look.controlWidth
        height: Look.controlUnit
        radius: Look.controlSliderRadius
        pressable: false

        function setAt(x) {
            const wanted = Math.max(0, Math.min(1, x / levelTrack.width));
            level.shown = wanted;
            level.moved(wanted);
        }

        Text {
            id: levelLabel
            x: Look.controlLabelX
            y: Look.controlLabelY
            text: level.label
            color: Look.controlLabelInk
            font: Look.controlLabel
            MouseArea {
                anchors.fill: parent
                anchors.margins: -6
                enabled: level.opens
                onClicked: level.opened()
            }
        }
        Item {
            width: 28
            height: 28
            x: level.lowX - width / 2
            y: Look.controlTrackMiddle - height / 2
            ControlGlyph {
                anchors.centerIn: parent
                kind: level.lowGlyph
                size: level.lowSign
                ink: Look.controlColors.labelsVibrantPrimaryAlpha
            }
            MouseArea {
                anchors.fill: parent
                onClicked: level.lowTapped()
            }
        }
        Item {
            id: levelTrack
            x: level.trackStart
            width: parent.width - x - level.trackEnd
            y: Look.controlTrackMiddle - height / 2
            height: levelDrag.pressed ? Look.controlTrackHeld
                : levelDrag.containsMouse ? Look.controlTrackOver : Look.controlTrack
            Behavior on height {
                NumberAnimation {
                    duration: D.Motion.instant
                    easing.type: D.Motion.outCubic
                }
            }
            Rectangle {
                anchors.fill: parent
                radius: height / 2
                color: Look.controlTrackBack
            }
            Rectangle {
                width: Math.max(parent.height, parent.width * level.shown)
                height: parent.height
                radius: height / 2
                color: Look.controlTrackFill
                visible: level.shown > 0
            }
        }
        // Taller than the track, so it is easy to take hold of.
        MouseArea {
            id: levelDrag
            x: levelTrack.x
            width: levelTrack.width
            y: Look.controlTrackMiddle - height / 2
            height: 28
            hoverEnabled: true
            preventStealing: true
            onPressed: mouse => level.setAt(mouse.x)
            onPositionChanged: mouse => {
                if (pressed) {
                    level.setAt(mouse.x);
                }
            }
            // Let go, the track follows the machine again.
            onReleased: level.shown = Qt.binding(() => level.value)
            onCanceled: level.shown = Qt.binding(() => level.value)
            onWheel: wheel => {
                level.setAt((level.value + (wheel.angleDelta.y > 0 ? 0.05 : -0.05)) * levelTrack.width);
                level.shown = Qt.binding(() => level.value);
            }
        }
        ControlGlyph {
            x: parent.width - level.highX - width / 2
            y: Look.controlTrackMiddle - height / 2
            kind: level.highGlyph
            size: level.highSign
            ink: Look.controlColors.labelsVibrantPrimaryAlpha
        }
    }

    // The controls. Each is made where it is shown: in the grid, in the edit panel, and
    // under the pointer while dragged, at the size of the place it is given. A loader
    // holding an action says which it is (its `kind`).

    // Wi-Fi where the machine has it, with the network it is on, as WaveOS shows it; and
    // where it has none, the cable: Ethernet, with the wired symbol the menu bar shows and
    // the connection's name. The disc turns it on and off; the name opens the list.
    Component {
        id: networkControl
        ControlToggle {
            glyph: !network.wifiPresent ? (network.wired ? "ethernet" : "network")
                : network.wifiOn && network.networkingOn ? "wifi" : "wifi-off"
            title: center.controlName("network")
            detail: {
                if (!network.networkingOn) {
                    return "Off";
                }
                if (!network.wifiPresent) {
                    if (!network.wired) {
                        return "Not Connected";
                    }
                    // A name the system made up for the cable (netplan-enp0s3, Wired
                    // connection 1) says nothing; then only that it is connected.
                    const name = network.wiredName;
                    return name.length === 0 || name.startsWith("netplan-") || /^Wired connection/.test(name)
                        ? "Connected" : name;
                }
                if (!network.wifiOn) {
                    return "Off";
                }
                return network.wifiName.length > 0 ? network.wifiName : "Not Connected";
            }
            active: network.networkingOn && (network.wifiOn || !network.wifiPresent)
            opens: true
            onOpened: center.openDetail("network")
            onTapped: {
                if (!network.wifiPresent) {
                    network.networkingOn = !network.networkingOn;
                } else if (!network.networkingOn) {
                    network.networkingOn = true;
                    network.wifiOn = true;
                } else {
                    network.wifiOn = !network.wifiOn;
                }
            }
        }
    }

    // Bluetooth, through BlueZ: on or off, and the paired devices when opened. With no
    // adapter it stays, faint, saying so, as WaveOS's Bluetooth does on a computer without one.
    Component {
        id: bluetoothControl
        ControlToggle {
            glyph: "bluetooth"
            title: "Bluetooth"
            detail: !bluetooth.available ? "Not Available" : bluetooth.powered ? "On" : "Off"
            active: bluetooth.available && bluetooth.powered
            unavailable: !bluetooth.available
            opens: true
            onOpened: center.openDetail("bluetooth")
            onTapped: {
                if (bluetooth.available) {
                    bluetooth.setPowered(!bluetooth.powered);
                } else if (round) {
                    center.openDetail("bluetooth");
                }
            }
        }
    }

    // Focus: Do Not Disturb, the one Focus WaveOS has (the notification server keeps it,
    // Notifications.cpp). Off it says only its name; on, the moon is lit indigo and it
    // says which Focus is on, as WaveOS's does.
    Component {
        id: focusControl
        ControlToggle {
            glyph: "focus"
            title: "Focus"
            detail: notifications.doNotDisturb ? "On" : ""
            active: notifications.doNotDisturb
            signOn: Look.controlFocusSignOn
            opens: true
            onOpened: center.openDetail("focus")
            onTapped: notifications.doNotDisturb = !notifications.doNotDisturb
        }
    }

    // The power mode, changed by pressing; or only the battery, where the machine has no
    // modes to choose from.
    Component {
        id: batteryControl
        ControlToggle {
            id: power
            readonly property bool modes: battery.profiles.length > 0
            glyph: "battery"
            level: battery.present ? battery.percent / 100 : 1
            // Names short enough to be read whole: a control's name is never cut.
            title: power.modes ? "Power" : "Battery"
            detail: !power.modes ? battery.percent + "%"
                : battery.profile === "power-saver" ? "Low Power"
                : battery.profile === "performance" ? "High Power" : "Automatic"
            active: power.modes && battery.profile !== "balanced" && battery.profile.length > 0
            onTapped: {
                if (!power.modes) {
                    center.openSettings("Battery");
                    return;
                }
                const order = ["balanced", "power-saver", "performance"].filter(p => battery.profiles.indexOf(p) >= 0);
                if (order.length > 0) {
                    battery.profile = order[(order.indexOf(battery.profile) + 1) % order.length];
                }
            }
        }
    }

    // The keyboard layout typed with (InputSources), its short name in the disc: pressed,
    // the next one, as the menu bar's input menu switches. With one layout only, the
    // keyboard's Settings, where more are added.
    Component {
        id: inputControl
        ControlToggle {
            readonly property var source: inputSources.sources.length > 0
                ? inputSources.sources[Math.min(inputSources.current, inputSources.sources.length - 1)] : null
            glyph: "keyboard"
            badge: source ? source.label : ""
            title: "Keyboard"
            detail: source ? source.name : "Not Set"
            onTapped: {
                if (inputSources.sources.length > 1) {
                    inputSources.select((inputSources.current + 1) % inputSources.sources.length);
                } else {
                    center.openSettings("Keyboard");
                }
            }
        }
    }

    // An action, or a thing switched on and off, with nothing more to it: its sign, and
    // two across its name. Which one is the `kind` of the loader holding it.
    Component {
        id: actionControl
        ControlToggle {
            readonly property string kind: parent && parent.kind !== undefined ? parent.kind : ""
            glyph: center.glyphOf(kind)
            title: center.controlName(kind)
            detail: center.stateOf(kind)
            active: center.isOn(kind)
            // Dark Mode's sign is black on white when on, as WaveOS's (Look.controlAppearanceSignOn).
            signOn: kind === "appearance" ? Look.controlAppearanceSignOn : Look.controlSignOn
            onTapped: center.act(kind)
        }
    }

    // What is playing, in any app that says. With nothing playing it says so, as WaveOS's
    // does, and its signs are faint.
    Component {
        id: playingControl
        ControlTile {
            width: 2 * Look.controlUnit + Look.controlGap
            height: 2 * Look.controlUnit + Look.controlGap
            radius: Look.controlLargeRadius
            pressable: false

            D.SquircleRect {
                id: artPlace
                x: Look.controlDiscInset
                y: Look.controlDiscInset
                width: Look.controlArt
                height: Look.controlArt
                radius: Look.controlArtRadius
                color: Look.controlArtEmpty
                visible: art.status !== Image.Ready
            }
            Image {
                id: art
                anchors.fill: artPlace
                source: nowPlaying.present ? nowPlaying.artUrl : ""
                sourceSize: Qt.size(2 * Look.controlArt, 2 * Look.controlArt)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                visible: false
            }
            // The picture's corners are rounded by cutting it to this shape.
            D.SquircleRect {
                id: artShape
                anchors.fill: artPlace
                radius: Look.controlArtRadius
                visible: false
                // Always drawn into a texture: one turned on only once the picture had come
                // was not taken up by the effect, which then drew nothing.
                layer.enabled: true
            }
            MultiEffect {
                anchors.fill: artPlace
                source: art
                maskEnabled: true
                maskSource: artShape
                visible: art.status === Image.Ready
            }

            // What is playing, or that nothing is: measured on the design, its capitals from 15 points in and 74.5
            // down, white at 0.9; the artist under it as a toggle's second line.
            Text {
                id: playingName
                x: Look.controlPlayingX
                y: Look.controlPlayingY
                width: parent.width - 2 * Look.controlPlayingX
                elide: Text.ElideRight
                text: nowPlaying.present && nowPlaying.title.length > 0 ? nowPlaying.title : "Not Playing"
                textFormat: Text.PlainText
                color: Look.controlPlayingInk
                font: Look.controlPlayingName
            }
            Text {
                x: Look.controlPlayingX
                y: playingName.y + Look.controlDetailY - Look.controlNameY
                width: parent.width - 2 * Look.controlPlayingX
                elide: Text.ElideRight
                visible: nowPlaying.present && nowPlaying.artist.length > 0
                text: nowPlaying.artist
                textFormat: Text.PlainText
                color: Look.controlDetailInk
                font: Look.controlDetail
            }

            // The signs' middles, measured on the design: 111 points down
            // the tile, and 29.5, 71 and 111 points in.
            PlaySign {
                kind: nowPlaying.playing ? "pause" : "play"
                size: Look.controlPlaySign
                idle: Look.controlPlayIdle
                x: Look.controlPlayX - width / 2
                y: Look.controlPlayMiddle - height / 2
                onTapped: nowPlaying.playPause()
            }
            PlaySign {
                kind: "backward"
                x: Look.controlBackwardX - width / 2
                y: Look.controlPlayMiddle - height / 2
                onTapped: nowPlaying.previous()
            }
            PlaySign {
                kind: "forward"
                x: Look.controlForwardX - width / 2
                y: Look.controlPlayMiddle - height / 2
                onTapped: nowPlaying.next()
            }
        }
    }

    // Display: the screen's brightness, a small sun at the start of the track and a large
    // one at its end, as the design's Control Center has it; measured on the design: the small sun's middle 23 points in, the large one's 24 from the
    // end, the track from 36 points in to 38 from the end. Not offered when no screen's
    // brightness can be set. Its name opens Dark Mode and Night Shift.
    Component {
        id: displayControl
        LevelTile {
            label: "Display"
            lowGlyph: "display-low"
            highGlyph: "display"
            value: brightness.level
            opens: true
            onOpened: center.openDetail("display")
            onMoved: value => brightness.setLevel(value)
        }
    }

    // Keyboard Brightness, where the keyboard is lit (UPower): the same slider as Display's.
    Component {
        id: keyboardLightControl
        LevelTile {
            label: "Keyboard Brightness"
            lowGlyph: "keyboard"
            highGlyph: "keyboard"
            lowSign: Look.controlDisplayLowSign - 2
            value: systemControls.keyboardLight
            onMoved: value => systemControls.setKeyboardLight(value)
        }
    }

    // Sound: the volume, on a thin track with no knob. The speaker at its start turns the
    // sound off and on. Measured on the design: the speaker
    // 16.3 to 26 points in, the track from 34; at the end the output button (Look.
    // controlOutput…), which here opens the outputs to choose from, as its name does.
    Component {
        id: soundControl
        LevelTile {
            label: "Sound"
            lowGlyph: machine.muted || machine.volume <= 0 ? "volume-muted" : "volume-low"
            highGlyph: "volume-high"
            lowSign: Look.controlSoundLowSign
            highSign: Look.controlSoundHighSign
            lowX: Look.controlSoundLowX
            highX: Look.controlOutputHighX
            trackStart: Look.controlSoundTrackStart
            trackEnd: Look.controlOutputTrackEnd
            value: machine.volume
            opens: true
            onOpened: center.openDetail("sound")
            onMoved: value => machine.setVolume(value)
            onLowTapped: machine.setMuted(!machine.muted)

            Rectangle {
                x: parent.width - Look.controlOutputX - width / 2
                y: Look.controlTrackMiddle - height / 2
                width: Look.controlOutputDisc
                height: Look.controlOutputDisc
                radius: width / 2
                color: Look.controlDiscOff
                scale: outputPress.pressed ? 0.9 : 1
                Behavior on scale {
                    NumberAnimation {
                        duration: outputPress.pressed ? D.Motion.instant : D.Motion.control
                        easing.type: D.Motion.outCubic
                    }
                }

                ControlGlyph {
                    anchors.centerIn: parent
                    kind: "audio-output"
                    size: Look.controlOutputSign
                    ink: Look.controlColors.labelsVibrantPrimaryAlpha
                }
                MouseArea {
                    id: outputPress
                    anchors.fill: parent
                    anchors.margins: -4
                    onClicked: center.openDetail("sound")
                }
            }
        }
    }

    // A press outside every tile and the panel: Control Center closes, and an edit is kept.
    // With a module opened out, it goes back to the tiles.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onPressed: center.detail !== "" ? center.closeDetail() : center.close()
    }

    // Escape leaves the edit mode, as Done does, or closes Control Center from a module
    // opened out.
    Shortcut {
        sequence: "Escape"
        enabled: center.editing || center.detail !== ""
        onActivated: center.editing ? center.finishEditing() : center.close()
    }

    Item {
        id: body

        x: parent.width - width - Look.controlEdge
        y: Look.controlTop
        width: Look.controlWidth
        height: center.detail !== "" ? detailPanel.height : tiles.height
        opacity: 0

        // A module opened out, in place of the tiles, which give way to it.
        ControlDetail {
            id: detailPanel
            center: center
            width: parent.width
            kind: center.shownDetail
            visible: opacity > 0
            opacity: center.detail !== "" ? 1 : 0
            scale: center.detail !== "" ? 1 : Look.controlPanelScale
            transformOrigin: Item.Top
            Behavior on opacity {
                NumberAnimation {
                    duration: D.Motion.control
                    easing.type: D.Motion.outCubic
                }
            }
            Behavior on scale {
                NumberAnimation {
                    duration: D.Motion.control
                    easing.type: D.Motion.outCubic
                }
            }
        }

        Item {
            id: tiles
            width: parent.width
            height: grid.height + (center.editing ? 0 : editButton.height)
            visible: opacity > 0
            opacity: center.detail !== "" ? 0 : 1
            Behavior on opacity {
                NumberAnimation {
                    duration: D.Motion.control
                    easing.type: D.Motion.outCubic
                }
            }

        Item {
            id: grid
            width: parent.width
            height: Math.max(0, center.shownRows * (Look.controlUnit + Look.controlGap) - Look.controlGap)

            // The empty places, under the tiles.
            Repeater {
                model: center.spares
                Rectangle {
                    required property var modelData
                    x: modelData.column * (Look.controlUnit + Look.controlGap)
                    y: modelData.row * (Look.controlUnit + Look.controlGap)
                    width: Look.controlUnit
                    height: Look.controlUnit
                    radius: width / 2
                    color: Look.controlEditSpare
                }
            }

            Repeater {
                model: center.allControls

                Item {
                    id: cell
                    required property string modelData
                    readonly property var place: center.placeOf(modelData)
                    readonly property bool dragged: center.dragId === modelData
                    // An action's kind, read by the action inside.
                    readonly property string kind: modelData

                    visible: place !== null
                    x: place ? place.column * (Look.controlUnit + Look.controlGap) : 0
                    y: place ? place.row * (Look.controlUnit + Look.controlGap) : 0
                    width: place ? place.w * (Look.controlUnit + Look.controlGap) - Look.controlGap : 0
                    height: place ? place.h * (Look.controlUnit + Look.controlGap) - Look.controlGap : 0
                    opacity: dragged ? 0 : 1
                    HoverHandler {
                        id: cellHover
                        enabled: center.editing
                    }
                    Behavior on x {
                        enabled: center.editing
                        NumberAnimation {
                            duration: D.Motion.control
                            easing.type: D.Motion.outCubic
                        }
                    }
                    Behavior on y {
                        enabled: center.editing
                        NumberAnimation {
                            duration: D.Motion.control
                            easing.type: D.Motion.outCubic
                        }
                    }

                    Loader {
                        id: tileLoader
                        readonly property string kind: cell.modelData
                        anchors.fill: parent
                        active: cell.place !== null
                        sourceComponent: center.catalog[cell.modelData].component
                    }

                    // While editing the tile does nothing when pressed: it is taken hold of
                    // and dragged to another place.
                    MouseArea {
                        id: hold
                        property point start
                        property bool moving: false
                        anchors.fill: parent
                        enabled: center.editing
                        preventStealing: true
                        onPressed: mouse => {
                            start = Qt.point(mouse.x, mouse.y);
                            moving = false;
                        }
                        onPositionChanged: mouse => {
                            const point = mapToItem(null, mouse.x, mouse.y);
                            if (!moving && Math.abs(mouse.x - start.x) + Math.abs(mouse.y - start.y) > 4) {
                                moving = true;
                                center.beginDrag(cell.modelData, false, point, start);
                            }
                            if (moving) {
                                center.moveDrag(point);
                            }
                        }
                        onReleased: mouse => {
                            if (moving) {
                                center.endDrag(mapToItem(null, mouse.x, mouse.y));
                            }
                            moving = false;
                        }
                        onCanceled: {
                            if (moving) {
                                center.cancelDrag();
                            }
                            moving = false;
                        }
                    }

                    RemoveBadge {
                        x: Look.controlEditBadgeX - width / 2
                        y: Look.controlEditBadgeY - height / 2
                        visible: opacity > 0
                        opacity: center.editing && !cell.dragged ? 1 : 0
                        Behavior on opacity {
                            NumberAnimation {
                                duration: D.Motion.instant
                                easing.type: D.Motion.outCubic
                            }
                        }
                        onTapped: center.removeControl(cell.modelData)
                    }

                    // The handle that makes it another size, at its bottom right corner,
                    // for a control that comes in more than one: dragged, the control takes
                    // the size of those it comes in nearest where the corner is.
                    Item {
                        id: handle
                        readonly property bool resizable: center.catalog[cell.modelData].sizes.length > 1
                        x: parent.width - width
                        y: parent.height - height
                        width: Look.controlResizeHandle
                        height: Look.controlResizeHandle
                        visible: center.editing && resizable && !cell.dragged && (cellHover.hovered || resize.pressed)

                        Canvas {
                            anchors.fill: parent
                            onPaint: {
                                const g = getContext("2d");
                                g.reset();
                                g.strokeStyle = Look.controlResizeInk;
                                g.lineWidth = 3;
                                g.lineCap = "round";
                                g.beginPath();
                                g.arc(2, 2, width - 6, 0, Math.PI / 2);
                                g.stroke();
                            }
                        }
                        MouseArea {
                            id: resize
                            property point start
                            property real startWidth
                            property real startHeight
                            anchors.fill: parent
                            anchors.margins: -6
                            preventStealing: true
                            cursorShape: Qt.SizeFDiagCursor
                            onPressed: mouse => {
                                start = mapToItem(null, mouse.x, mouse.y);
                                startWidth = cell.width;
                                startHeight = cell.height;
                            }
                            onPositionChanged: mouse => {
                                const now = mapToItem(null, mouse.x, mouse.y);
                                const step = Look.controlUnit + Look.controlGap;
                                center.resizeControl(cell.modelData,
                                                     Math.max(1, Math.round((startWidth + now.x - start.x + Look.controlGap) / step)),
                                                     Math.max(1, Math.round((startHeight + now.y - start.y + Look.controlGap) / step)));
                            }
                        }
                    }
                }
            }
        }

        // WaveOS's opens the editor of its controls, and so does this.
        Item {
            id: editButton
            y: grid.height
            width: parent.width
            height: Look.controlEditHeight + 4 + Look.controlGap
            visible: !center.editing

            ControlTile {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                width: edit.implicitWidth + 2 * Look.controlEditPadding
                height: Look.controlEditHeight
                onTapped: center.startEditing()

                // Measured on the design: the capsule 94 by
                // 24, 16 under the last tile; its words' capitals 7.3 to 16.6 down, white
                // at 0.55.
                Text {
                    id: edit
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: Look.controlEditTextY
                    text: "Edit Controls"
                    color: Look.controlEditInk
                    font: Look.controlEditFont
                }
            }
        }
        }
    }

    // The panel of controls to add, to the tiles' left.
    ControlGallery {
        id: gallery
        center: center
        x: body.x - Look.controlEditPanelGap - width
        y: Look.controlEditPanelTop
        width: Look.controlEditPanelWidth
        height: center.height - Look.controlEditPanelTop - Look.controlEditPanelBottom
        shown: center.editing && center.shown
    }

    // The control being dragged, under the pointer, a little larger.
    Loader {
        id: ghost
        readonly property string kind: center.dragId
        x: center.dragPoint.x - center.dragGrab.x
        y: center.dragPoint.y - center.dragGrab.y
        width: center.dragId !== "" ? center.sizeOf(center.dragId).w * (Look.controlUnit + Look.controlGap) - Look.controlGap : 0
        height: center.dragId !== "" ? center.sizeOf(center.dragId).h * (Look.controlUnit + Look.controlGap) - Look.controlGap : 0
        active: center.dragId !== ""
        sourceComponent: center.dragId !== "" ? center.catalog[center.dragId].component : null
        scale: Look.controlEditDragScale
        transformOrigin: Item.TopLeft
        enabled: false
    }
}
