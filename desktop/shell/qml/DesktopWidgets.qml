pragma ComponentBehavior: Bound
import QtQuick
import org.kde.layershell as LayerShell
import org.kde.taskmanager as TaskManager
import WaveOS.Design as D
import WaveOSShell
import "WidgetCatalog.js" as Catalog

// The widgets on the desktop, as the design has them: on the wallpaper and under every
// window, starting at the top left on the WidgetMetrics grid. A widget is small (one cell), medium (two abreast) or large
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
    readonly property var placed: layout.cells
    // The pointer is over the widgets or the buttons under them.
    property int pointedWidgets: 0
    property bool pointed: pointedWidgets > 0 || hoverWait.running || buttonsHover.hovered
    // "Edit Widgets" was put away with its ×; it comes back the next time the pointer does.
    property bool dismissed: false
    // An app's window is in front.
    readonly property bool dimmed: !raised && (appearance.widgetStyle === "monochrome"
        || (appearance.widgetStyle === "automatic" && (Look.clearIcons || Look.tintedIcons
            || (frontWindow.known && !frontWindow.desktop))))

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

    // The panel occupies the right edge. Leave the rest of the desktop visible.
    readonly property real panelLeft: ShellState.notificationCenterShown
        ? width - Look.notificationCenterTravel : width

    // The grid: a column counted from the right edge, a row down from the top. A widget two
    // cells wide takes its column and the one to its left.
    readonly property real usableWidth: width - ShellState.dockInsets.x - ShellState.dockInsets.y
    readonly property int columns: Math.max(1, Math.floor((usableWidth - WidgetMetrics.widgetEdge + WidgetMetrics.widgetGap) / WidgetMetrics.widgetPitch))
    readonly property int rows: Math.max(1, Math.floor((height - ShellState.dockInsets.z - WidgetMetrics.widgetTop + WidgetMetrics.widgetGap) / WidgetMetrics.widgetPitch))
    // The columns to fill first: from the right.
    readonly property var order: Array.from({ length: columns }, (_, i) => i)
    // The first edit must not change the origin of the grid.
    readonly property real gridRight: ShellState.dockInsets.x + Math.min(usableWidth, WidgetMetrics.widgetEdge
        + (columns - 1) * WidgetMetrics.widgetPitch + WidgetMetrics.widgetSize)
    function cellX(column) {
        return gridRight - WidgetMetrics.widgetSize - column * WidgetMetrics.widgetPitch;
    }
    function cellY(row) {
        return WidgetMetrics.widgetTop + row * WidgetMetrics.widgetPitch;
    }
    // Where a widget of `size` starting at `column` has its left edge.
    function widgetX(column, size) {
        return cellX(column + Catalog.span(size).w - 1);
    }
    // The cell nearest a widget of `size` whose top left is at (x, y).
    function nearest(x, y, size) {
        const span = Catalog.span(size);
        const right = x + WidgetMetrics.widgetWidth(size) - WidgetMetrics.widgetSize;
        return {
            column: Math.max(0, Math.min(columns - span.w, Math.round((gridRight - WidgetMetrics.widgetSize - right) / WidgetMetrics.widgetPitch))),
            row: Math.max(0, Math.min(rows - span.h, Math.round((y - WidgetMetrics.widgetTop) / WidgetMetrics.widgetPitch)))
        };
    }

    readonly property Item gridArea: desk.contentItem
    readonly property WidgetBoard board: layout

    function configure(index) {
        menu.dismiss();
        const w = placed[index];
        if (!w || !Catalog.kindOf(w.kind) || !Catalog.kindOf(w.kind).editable) {
            return;
        }
        configuring = index;
        editor.open(w.kind, w.options || {}, Qt.rect(widgetX(w.column, w.size), cellY(w.row), WidgetMetrics.widgetWidth(w.size), WidgetMetrics.widgetHeight(w.size)));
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

    WidgetBoard {
        id: layout
        columns: desk.columns
        rows: desk.rows
        order: desk.order
        initial: Catalog.desktopDefaults(columns, rows)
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
        width: WidgetMetrics.widgetWidth(size)
        height: WidgetMetrics.widgetHeight(size)
        radius: WidgetMetrics.widgetRadius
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

            visible: kind !== undefined && (appearance.desktopWidgets || desk.raised) && opacity > 0
            opacity: ShellState.notificationCenterShown && x + width > desk.panelLeft ? 0 : 1
            Behavior on opacity {
                NumberAnimation {
                    duration: D.Motion.control
                    easing.type: D.Motion.outCubic
                }
            }
            x: desk.widgetX(modelData.column, size)
            y: desk.cellY(modelData.row)
            z: drag.active ? 2 : 1
            width: WidgetMetrics.widgetWidth(size)
            height: WidgetMetrics.widgetHeight(size)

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
                        layout.move(widget.index, cell.column, cell.row);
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
                x: -WidgetMetrics.widgetBadge / 2 + 6
                y: -WidgetMetrics.widgetBadge / 2 + 6
                width: WidgetMetrics.widgetBadge
                height: WidgetMetrics.widgetBadge

                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: takeAway.pressed ? WidgetMetrics.widgetBadgePressed : WidgetMetrics.widgetBadgeFill
                    border.width: 0.5
                    border.color: WidgetMetrics.widgetBadgeRim
                }
                D.Glyph {
                    anchors.centerIn: parent
                    width: 10
                    height: 10
                    name: "dash"
                    size: 10
                    weight: Font.Bold
                    color: WidgetMetrics.widgetBadgeInk
                }
                TapHandler {
                    id: takeAway
                    onTapped: layout.remove(widget.index)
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

        WidgetSizeItem { widgetMenu: menu; size: "small"; onChosen: layout.resize(menu.widgetIndex, "small") }
        WidgetSizeItem { widgetMenu: menu; size: "medium"; onChosen: layout.resize(menu.widgetIndex, "medium") }
        WidgetSizeItem { widgetMenu: menu; size: "large"; onChosen: layout.resize(menu.widgetIndex, "large") }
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
                    layout.remove(menu.widgetIndex);
                }
            }
        }
    }

    // The widgets' extent, for the buttons under them.
    readonly property real groupLeft: placed.length ? Math.min(...placed.map(w => widgetX(w.column, w.size))) : 0
    readonly property real groupRight: placed.length ? Math.max(...placed.map(w => widgetX(w.column, w.size) + WidgetMetrics.widgetWidth(w.size))) : 0
    readonly property real groupBottom: placed.length ? Math.max(...placed.map(w => cellY(w.row) + WidgetMetrics.widgetHeight(w.size))) : 0

    // "Edit Widgets" and the × beside it, centred under the widgets.
    Row {
        id: buttons
        x: (desk.groupLeft + desk.groupRight) / 2 - width / 2
        y: desk.groupBottom + WidgetMetrics.widgetButtonGap
        spacing: WidgetMetrics.widgetButtonSpacing
        visible: opacity > 0
        opacity: !ShellState.notificationCenterShown && desk.placed.length > 0 && desk.pointed && !desk.dismissed && !desk.editing ? 1 : 0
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
            width: editLabel.implicitWidth + 2 * WidgetMetrics.widgetButtonPadding
            height: WidgetMetrics.widgetButtonHeight

            WidgetPlate {
                anchors.fill: parent
                radius: height / 2
                fill: WidgetMetrics.widgetButtonFill
                hairline: WidgetMetrics.widgetButtonHairline
                rimWidth: 0
                shadow: false
                maskInput: !desk.raised
                saturation: desk.dimmed ? WidgetMetrics.widgetDimSaturation : WidgetMetrics.widgetPlateSaturation
            }
            Text {
                id: editLabel
                anchors.centerIn: parent
                text: "Edit Widgets"
                color: WidgetMetrics.widgetButtonInk
                font: D.Tokens.subheadlineRegular
                opacity: editTap.pressed ? 0.6 : 1
            }
            TapHandler {
                id: editTap
                onTapped: desk.edit()
            }
        }
        Item {
            width: WidgetMetrics.widgetButtonHeight
            height: WidgetMetrics.widgetButtonHeight

            WidgetPlate {
                anchors.fill: parent
                radius: height / 2
                fill: WidgetMetrics.widgetButtonFill
                hairline: WidgetMetrics.widgetButtonHairline
                rimWidth: 0
                shadow: false
                maskInput: !desk.raised
                saturation: desk.dimmed ? WidgetMetrics.widgetDimSaturation : WidgetMetrics.widgetPlateSaturation
            }
            D.Glyph {
                anchors.centerIn: parent
                width: 11
                height: 11
                name: "close"
                size: 11
                weight: Font.Medium
                color: WidgetMetrics.widgetButtonInk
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
        onPicked: (kind, size) => layout.add(kind, size)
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
        onChosen: options => layout.setOptions(desk.configuring, options)
        onClosed: desk.configuring = -1
    }
}
