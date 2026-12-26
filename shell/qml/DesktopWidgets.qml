pragma ComponentBehavior: Bound
import QtQuick
import org.kde.layershell as LayerShell
import org.kde.taskmanager as TaskManager
import WaveOS.Design as D
import WaveOSShell
import "WidgetCatalog.js" as Catalog

// The widgets on the desktop, as the design has them: on the wallpaper and under every
// window, at the top right to begin with (the Clock and the Calendar), on a grid that
// starts there (Look.widget*). A widget is small (one cell), medium (two abreast) or large
// (two by two), as its kind allows (WidgetCatalog.js).
//
// Under the pointer, the widgets show "Edit Widgets" under them, as WaveOS shows it. That,
// or "Edit Widgets…" in a widget's menu, starts editing: the windows move aside into the
// Dock and come back after, the widgets get a badge that takes one away, they can
// be dragged to another place on the grid, and the gallery at the bottom of the screen adds
// more. Done, Escape or a click on the bare desktop ends it. A widget's menu also changes
// its size. Where they are is kept in ~/.config/waveos/widgets.json (WidgetLayout).
//
// While an app's window is in front the widgets go pale, as the design's do, and come back
// to their colours when the desktop is (FrontWindow).
//
// The window covers the screen under the menu bar, on the layer under ordinary windows,
// and is clear; only the widgets take the pointer, everything else goes through to the
// desktop. While editing, it is lifted over the windows and takes the whole screen.
Window {
    id: desk

    property bool editing: false
    // The widget whose options are open (WidgetEditor), or -1.
    property int configuring: -1
    // Editing or setting a widget's options: the window is over the windows and takes the
    // whole screen, so a click anywhere ends it.
    readonly property bool raised: editing || configuring >= 0
    // Now, moved on every second for the clocks.
    property date now: new Date()
    // The widgets shown: [{kind, column, row, size}].
    property var placed: []
    // The pointer is over the widgets or the buttons under them.
    property int pointedWidgets: 0
    property bool pointed: pointedWidgets > 0 || hoverWait.running || buttonsHover.hovered
    // "Edit Widgets" was put away with its ×; it comes back the next time the pointer does.
    property bool dismissed: false
    // An app's window is in front.
    readonly property bool dimmed: !raised && frontWindow.known && !frontWindow.desktop

    width: Screen.width
    height: Screen.height
    visible: true
    color: "transparent"
    title: "Widgets"

    LayerShell.Window.scope: "waveos-widgets"
    LayerShell.Window.layer: desk.raised ? LayerShell.Window.LayerTop : LayerShell.Window.LayerBottom
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorBottom
        | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
    // Under the menu bar, which keeps its own height clear.
    LayerShell.Window.exclusionZone: 0
    LayerShell.Window.keyboardInteractivity: desk.raised ? LayerShell.Window.KeyboardInteractivityOnDemand
        : LayerShell.Window.KeyboardInteractivityNone

    // While Notification Center is open the widgets make way for its own, which lie where
    // these start: they fade out as it comes in and back as it goes (ShellState).
    property real presence: ShellState.notificationCenterShown ? 0 : 1
    Behavior on presence {
        NumberAnimation {
            duration: D.Motion.control
            easing.type: D.Motion.outCubic
        }
    }
    Binding {
        target: desk.contentItem
        property: "opacity"
        value: desk.presence
    }

    // The grid: a column counted from the right edge, a row down from the top. A widget two
    // cells wide takes its column and the one to its left.
    readonly property int columns: Math.max(1, Math.floor((width - Look.widgetEdge + Look.widgetGap) / Look.widgetPitch))
    readonly property int rows: Math.max(1, Math.floor((height - Look.widgetTop + Look.widgetGap) / Look.widgetPitch))
    // The columns to fill first: from the right.
    readonly property var order: Array.from({ length: columns }, (_, i) => i)
    function cellX(column) {
        return width - Look.widgetEdge - Look.widgetSize - column * Look.widgetPitch;
    }
    function cellY(row) {
        return Look.widgetTop + row * Look.widgetPitch;
    }
    // Where a widget of `size` starting at `column` has its left edge.
    function widgetX(column, size) {
        return cellX(column + Catalog.span(size).w - 1);
    }
    // The cell nearest a widget of `size` whose top left is at (x, y).
    function nearest(x, y, size) {
        const span = Catalog.span(size);
        const right = x + Look.widgetWidth(size) - Look.widgetSize;
        return {
            column: Math.max(0, Math.min(columns - span.w, Math.round((width - Look.widgetEdge - Look.widgetSize - right) / Look.widgetPitch))),
            row: Math.max(0, Math.min(rows - span.h, Math.round((y - Look.widgetTop) / Look.widgetPitch)))
        };
    }

    function store() {
        layout.save(placed);
    }
    // A widget of `kind` and `size` in the first place it fits, along the top first, from
    // the right.
    function add(kind, size) {
        const place = Catalog.firstFree(placed, size, columns, rows, order);
        if (place) {
            placed = placed.concat([{ kind: kind, column: place.column, row: place.row, size: size }]);
            store();
        }
    }
    function remove(index) {
        const kept = placed.slice();
        kept.splice(index, 1);
        placed = kept;
        store();
    }
    // A widget dragged to a cell; one of its size already there changes places with it.
    function move(index, column, row) {
        const out = Catalog.moved(placed, index, column, row, columns, rows);
        if (out) {
            placed = out;
            store();
        }
    }
    // For a widget dragged out of the gallery (WidgetCarrier): whether it fits a place, and
    // putting it there.
    readonly property Item gridArea: desk.contentItem
    function fitsAt(column, row, size) {
        return Catalog.fits(placed, column, row, size, columns, rows, -1);
    }
    function addAt(kind, size, column, row) {
        placed = placed.concat([{ kind: kind, column: column, row: row, size: size }]);
        store();
    }
    // A widget's options, as its editor sets them.
    function setOptions(index, options) {
        if (index < 0 || index >= placed.length) {
            return;
        }
        const out = placed.map(w => Object.assign({}, w));
        out[index].options = options;
        placed = out;
        store();
    }
    // Opens the options of the widget at index beside it.
    function configure(index) {
        menu.dismiss();
        const w = placed[index];
        if (!w || !Catalog.kindOf(w.kind) || !Catalog.kindOf(w.kind).editable) {
            return;
        }
        configuring = index;
        editor.open(w.kind, w.options || {}, Qt.rect(widgetX(w.column, w.size), cellY(w.row), Look.widgetWidth(w.size), Look.widgetHeight(w.size)));
    }
    function resize(index, size) {
        const out = Catalog.resized(placed, index, size, columns, rows, order);
        if (out) {
            placed = out;
            store();
        }
    }

    // Editing moves the windows aside, as WaveOS does, so the gallery never lies over one:
    // each window showing is put away in the Dock, and those come back when it is done,
    // the app that was in front in front again. (KWin's own Show Desktop would hide the
    // shell's menu bar, widgets and gallery with them.)
    property var aside: []
    property string asideFront: ""
    function edit() {
        menu.dismiss();
        if (!desk.editing) {
            const put = [];
            for (let i = 0; i < windowList.count; i++) {
                const window = windowList.objectAt(i);
                if (window && window.isWindow && !window.minimized && window.windowId !== "") {
                    put.push(window.windowId);
                    if (window.active) {
                        desk.asideFront = window.windowId;
                    }
                    ShellState.hide(window.windowId);
                    tasks.requestToggleMinimized(tasks.makeModelIndex(i));
                }
            }
            desk.aside = put;
        }
        desk.editing = true;
    }
    function finish() {
        editor.close();
        if (desk.editing) {
            let front = null;
            for (let i = 0; i < windowList.count; i++) {
                const window = windowList.objectAt(i);
                if (window && window.minimized && desk.aside.indexOf(window.windowId) >= 0) {
                    tasks.requestToggleMinimized(tasks.makeModelIndex(i));
                    if (window.windowId === desk.asideFront) {
                        front = tasks.makeModelIndex(i);
                    }
                }
            }
            if (front) {
                Qt.callLater(() => tasks.requestActivate(front));
            }
            desk.aside = [];
            desk.asideFront = "";
        }
        desk.editing = false;
    }

    // The windows on this desktop, for moving them aside.
    TaskManager.VirtualDesktopInfo {
        id: desktops
    }
    TaskManager.TasksModel {
        id: tasks
        virtualDesktop: desktops.currentDesktop
        filterByVirtualDesktop: true
        filterByActivity: false
        groupMode: TaskManager.TasksModel.GroupDisabled
    }
    Instantiator {
        id: windowList
        model: tasks
        delegate: QtObject {
            required property var model
            readonly property bool isWindow: model.IsWindow === true
            readonly property bool minimized: model.IsMinimized === true
            readonly property bool active: model.IsActive === true
            // The window manager's own name for the window, which stays as the list changes.
            readonly property string windowId: model.WinIdList && model.WinIdList.length ? String(model.WinIdList[0]) : ""
        }
    }

    WidgetLayout {
        id: layout
    }
    // What WaveOS starts with: the Clock, and the Calendar to its right.
    Component.onCompleted: {
        placed = layout.placed ? layout.widgets : [
            { kind: "clock", column: 1, row: 0, size: "small" },
            { kind: "calendar", column: 0, row: 0, size: "small" }
        ];
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: desk.now = new Date()
    }

    // Leaving the widgets for the buttons under them crosses a gap: the buttons stay a moment.
    Timer {
        id: hoverWait
        interval: 600
    }
    onPointedChanged: {
        if (!pointed) {
            dismissed = false;
        }
    }

    // While editing, the bare desktop: a click on it is done. With a widget's options open,
    // it closes them.
    MouseArea {
        anchors.fill: parent
        enabled: desk.raised
        onClicked: desk.configuring >= 0 ? editor.close() : desk.finish()
    }
    Item {
        focus: true
        Keys.onEscapePressed: desk.configuring >= 0 ? editor.close() : desk.finish()
    }

    // Where a widget being dragged will land.
    D.SquircleRect {
        id: landing
        property bool shown: false
        property string size: "small"
        visible: shown
        width: Look.widgetWidth(size)
        height: Look.widgetHeight(size)
        radius: Look.widgetRadius
        color: Qt.rgba(1, 1, 1, 0.18)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.45)
    }

    Repeater {
        model: desk.placed

        Item {
            id: widget
            required property var modelData
            required property int index
            readonly property var kind: Catalog.kindOf(modelData.kind)
            readonly property string size: modelData.size || "small"

            visible: kind !== undefined
            x: desk.widgetX(modelData.column, size)
            y: desk.cellY(modelData.row)
            z: drag.active ? 2 : 1
            width: Look.widgetWidth(size)
            height: Look.widgetHeight(size)

            WidgetFace {
                kind: widget.modelData.kind
                size: widget.size
                now: desk.now
                dimmed: desk.dimmed
                options: widget.modelData.options || ({})
                maskInput: !desk.raised
            }

            HoverHandler {
                onHoveredChanged: {
                    desk.pointedWidgets += hovered ? 1 : -1;
                    if (!hovered) {
                        hoverWait.restart();
                    }
                }
                Component.onDestruction: if (hovered) desk.pointedWidgets -= 1
            }
            DragHandler {
                id: drag
                enabled: desk.editing
                onActiveChanged: {
                    if (active) {
                        landing.size = widget.size;
                        landing.shown = true;
                    } else {
                        landing.shown = false;
                        const cell = desk.nearest(widget.x, widget.y, widget.size);
                        // Put back where it was first, so a move to the same cell is seen.
                        widget.x = Qt.binding(() => desk.widgetX(widget.modelData.column, widget.size));
                        widget.y = Qt.binding(() => desk.cellY(widget.modelData.row));
                        desk.move(widget.index, cell.column, cell.row);
                    }
                }
                onCentroidChanged: {
                    if (active) {
                        const cell = desk.nearest(widget.x, widget.y, widget.size);
                        landing.x = desk.widgetX(cell.column, widget.size);
                        landing.y = desk.cellY(cell.row);
                    }
                }
            }
            // While editing, a click on a widget with options opens them, as on WaveOS.
            TapHandler {
                enabled: desk.editing && widget.kind !== undefined && widget.kind.editable === true
                onTapped: desk.configure(widget.index)
            }
            TapHandler {
                acceptedButtons: Qt.RightButton
                onTapped: (point) => {
                    menu.widgetIndex = widget.index;
                    menu.popup(widget, point.position.x - menu.roomLeft, point.position.y - menu.roomTop);
                }
            }

            // The badge that takes the widget away, at its top left while editing.
            Item {
                visible: desk.editing
                x: -Look.widgetBadge / 2 + 6
                y: -Look.widgetBadge / 2 + 6
                width: Look.widgetBadge
                height: Look.widgetBadge

                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: takeAway.pressed ? Look.widgetBadgePressed : Look.widgetBadgeFill
                    border.width: 0.5
                    border.color: Look.widgetBadgeRim
                }
                D.Glyph {
                    anchors.centerIn: parent
                    width: 10
                    height: 10
                    name: "dash"
                    size: 10
                    weight: Font.Bold
                    color: Look.widgetBadgeInk
                }
                TapHandler {
                    id: takeAway
                    onTapped: desk.remove(widget.index)
                }
            }
        }
    }

    // A widget's menu: its sizes, as the design has them at the top of it, then editing and
    // taking it away.
    DropMenu {
        id: menu
        property int widgetIndex: -1
        readonly property var widget: widgetIndex >= 0 && widgetIndex < desk.placed.length ? desk.placed[widgetIndex] : null
        readonly property var sizes: widget && Catalog.kindOf(widget.kind) ? Catalog.kindOf(widget.kind).sizes : []

        WidgetSizeItem { widgetMenu: menu; size: "small"; onChosen: desk.resize(menu.widgetIndex, "small") }
        WidgetSizeItem { widgetMenu: menu; size: "medium"; onChosen: desk.resize(menu.widgetIndex, "medium") }
        WidgetSizeItem { widgetMenu: menu; size: "large"; onChosen: desk.resize(menu.widgetIndex, "large") }
        DropMenuSeparator {
            present: menu.sizes.length > 1
        }
        DropMenuItem {
            present: menu.widget !== null && Catalog.kindOf(menu.widget.kind) !== undefined && Catalog.kindOf(menu.widget.kind).editable === true
            text: menu.widget && Catalog.kindOf(menu.widget.kind) ? "Edit “" + Catalog.kindOf(menu.widget.kind).name + "”" : ""
            onTriggered: desk.configure(menu.widgetIndex)
        }
        DropMenuItem { text: "Edit Widgets…"; onTriggered: desk.edit() }
        DropMenuSeparator {}
        DropMenuItem {
            text: "Remove Widget"
            onTriggered: {
                if (menu.widgetIndex >= 0) {
                    desk.remove(menu.widgetIndex);
                }
            }
        }
    }

    // The widgets' extent, for the buttons under them.
    readonly property real groupLeft: placed.length ? Math.min(...placed.map(w => widgetX(w.column, w.size))) : 0
    readonly property real groupRight: placed.length ? Math.max(...placed.map(w => widgetX(w.column, w.size) + Look.widgetWidth(w.size))) : 0
    readonly property real groupBottom: placed.length ? Math.max(...placed.map(w => cellY(w.row) + Look.widgetHeight(w.size))) : 0

    // "Edit Widgets" and the × beside it, centred under the widgets.
    Row {
        id: buttons
        x: (desk.groupLeft + desk.groupRight) / 2 - width / 2
        y: desk.groupBottom + Look.widgetButtonGap
        spacing: Look.widgetButtonSpacing
        visible: opacity > 0
        opacity: desk.placed.length > 0 && desk.pointed && !desk.dismissed && !desk.editing ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: D.Motion.instant
                easing.type: D.Motion.outCubic
            }
        }

        HoverHandler {
            id: buttonsHover
        }

        Item {
            width: editLabel.implicitWidth + 2 * Look.widgetButtonPadding
            height: Look.widgetButtonHeight

            WidgetPlate {
                anchors.fill: parent
                radius: height / 2
                fill: Look.widgetButtonFill
                hairline: Look.widgetButtonHairline
                rimWidth: 0
                shadow: false
                maskInput: !desk.raised
                saturation: desk.dimmed ? Look.widgetDimSaturation : Look.widgetPlateSaturation
            }
            Text {
                id: editLabel
                anchors.centerIn: parent
                text: "Edit Widgets"
                color: Look.widgetButtonInk
                font: D.Tokens.subheadlineRegular
                opacity: editTap.pressed ? 0.6 : 1
            }
            TapHandler {
                id: editTap
                onTapped: desk.edit()
            }
        }
        Item {
            width: Look.widgetButtonHeight
            height: Look.widgetButtonHeight

            WidgetPlate {
                anchors.fill: parent
                radius: height / 2
                fill: Look.widgetButtonFill
                hairline: Look.widgetButtonHairline
                rimWidth: 0
                shadow: false
                maskInput: !desk.raised
                saturation: desk.dimmed ? Look.widgetDimSaturation : Look.widgetPlateSaturation
            }
            D.Glyph {
                anchors.centerIn: parent
                width: 11
                height: 11
                name: "close"
                size: 11
                weight: Font.Medium
                color: Look.widgetButtonInk
                opacity: closeTap.pressed ? 0.6 : 1
            }
            TapHandler {
                id: closeTap
                onTapped: desk.dismissed = true
            }
        }
    }

    // The gallery: the widgets there are, to add, and Done.
    WidgetGallery {
        id: gallery
        // Over the widgets, which may lie where it comes up.
        z: 10
        now: desk.now
        // It steps down while a widget's options are open beside the widget.
        shown: desk.editing && desk.configuring < 0
        destination: "the desktop"
        onPicked: (kind, size) => desk.add(kind, size)
        onDone: desk.finish()
        onDragBegan: (kind, size, point, grab) => carrier.begin(kind, size, point, grab)
        onDragMoved: point => carrier.move(point)
        onDragEnded: point => carrier.end(point)
    }
    WidgetCarrier {
        id: carrier
        grid: desk
        gallery: gallery
        now: desk.now
    }
    // A widget's options, beside it.
    WidgetEditor {
        id: editor
        z: 15
        now: desk.now
        onChosen: options => desk.setOptions(desk.configuring, options)
        onClosed: desk.configuring = -1
    }
}
