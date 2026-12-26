pragma ComponentBehavior: Bound
import QtQuick
import org.kde.layershell as LayerShell
import WaveOS.Design as D
import WaveOSShell
import "WidgetCatalog.js" as Catalog

// Notification Center, opened from the date and time at the end of the menu bar, as on
// the design. It slides in from the right edge of the screen and back off it when closed
// (Look.notificationCenter*). There is no panel: a column of widgets lies on the wallpaper
// down the right of the screen, two small ones abreast, with "Edit Widgets" and a round ×
// centred under them, and over the widgets the notifications delivered, grouped by app
// (NotificationList, from the shell's own notification server, Notifications). "Clear All
// Notifications", offered under the ×, clears them.
//
// Its widgets are its own, not the desktop's: WaveOS keeps the two apart. Which there are
// and in what order is kept in ~/.config/waveos/notification-center-widgets.json
// (WidgetLayout), as a list of {kind, column, row, size}, the column counted from the right.
// Until the account changes them, they are the Clock and the Calendar, as WaveOS starts
// with. Edit Widgets opens the same editing as the desktop's: a badge on each widget
// takes it away, a widget can be dragged to another place, and the gallery at the bottom
// of the screen (WidgetGallery) adds more. Done, Escape or a click outside ends it.
//
// The window covers the screen under the menu bar and is clear but for the column, so a
// press anywhere else closes Notification Center, as do Escape and the clock again.
Window {
    id: center

    property bool shown: false
    property bool editing: false
    // The widget whose options are open (WidgetEditor), or -1.
    property int configuring: -1
    // Now, moved on every second for the clocks while it is open.
    property date now: new Date()
    // The widgets shown: [{kind, column, row, size}].
    property var placed: []
    // How far right of its place the column is: all the way off the screen while closed.
    property real offset: Look.notificationCenterTravel

    width: Screen.width
    height: Screen.height
    visible: false
    color: "transparent"
    title: "Notification Center"

    // A scope the window manager takes for a utility, not an ordinary window: it then
    // leaves the window's coming and going alone, which the column animates itself.
    LayerShell.Window.scope: "utility"
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorBottom
        | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
    // The menu bar keeps its own height clear, so this window starts under it. It takes
    // the keyboard while it is open, for Escape.
    LayerShell.Window.keyboardInteractivity: center.shown ? LayerShell.Window.KeyboardInteractivityExclusive
                                                          : LayerShell.Window.KeyboardInteractivityNone
    LayerShell.Window.exclusionZone: 0

    function open() { shown = true }
    function close() { shown = false }
    function toggle() { shown = !shown }

    // The window is there only while the column is on the screen. The desktop's widgets
    // make way while it is open, and come back as it goes (ShellState).
    onShownChanged: {
        if (shown) {
            leave.stop();
            center.now = new Date();
            ShellState.notificationCenterShown = true;
            center.visible = true;
            arrive.restart();
        } else {
            center.finishEditing();
            hint.shown = false;
            ShellState.notificationCenterShown = false;
            arrive.stop();
            leave.restart();
        }
    }
    NumberAnimation {
        id: arrive
        target: center
        property: "offset"
        to: 0
        duration: D.Motion.spatial
        easing.type: D.Motion.outCubic
    }
    SequentialAnimation {
        id: leave
        NumberAnimation {
            target: center
            property: "offset"
            to: Look.notificationCenterTravel
            duration: D.Motion.control
            easing.type: D.Motion.outCubic
        }
        ScriptAction {
            script: center.visible = false
        }
    }

    Timer {
        interval: 1000
        running: center.visible
        repeat: true
        onTriggered: center.now = new Date()
    }

    // The grid: two columns, counted from the right, and as many rows as fit above the
    // buttons under them and the Dock. A medium or large widget takes both columns.
    readonly property int columns: Look.notificationCenterColumns
    readonly property int rows: Math.max(1, Math.floor((height - Look.notificationCenterTop - Look.galleryBottom
        - Look.widgetButtonGap - Look.widgetButtonHeight + Look.widgetGap) / Look.widgetPitch))
    // The columns to fill first: from the left, as WaveOS fills Notification Center.
    readonly property var order: Array.from({ length: columns }, (_, i) => columns - 1 - i)
    function cellX(column) {
        return (columns - 1 - column) * Look.widgetPitch;
    }
    function cellY(row) {
        return row * Look.widgetPitch;
    }
    // Where a widget of `size` starting at `column` has its left edge.
    function widgetX(column, size) {
        return cellX(column + Catalog.span(size).w - 1);
    }
    // The cell nearest a widget of `size` whose top left is at (x, y), in the column.
    function nearest(x, y, size) {
        const span = Catalog.span(size);
        return {
            column: Math.max(0, Math.min(columns - span.w, columns - span.w - Math.round(x / Look.widgetPitch))),
            row: Math.max(0, Math.min(rows - span.h, Math.round(y / Look.widgetPitch)))
        };
    }

    function store() {
        layout.save(placed);
    }
    // A widget of `kind` and `size` in the first place it fits, left to right and then
    // down, as WaveOS fills Notification Center.
    function add(kind, size) {
        const place = Catalog.firstFree(placed, size, columns, rows, order);
        if (place) {
            placed = placed.concat([{ kind: kind, column: place.column, row: place.row, size: size }]);
            store();
        }
    }
    // For a widget dragged out of the gallery (WidgetCarrier): whether it fits a place, and
    // putting it there.
    readonly property Item gridArea: body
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
        const w = placed[index];
        if (!w || !Catalog.kindOf(w.kind) || !Catalog.kindOf(w.kind).editable) {
            return;
        }
        configuring = index;
        const at = body.mapToItem(center.contentItem, widgetX(w.column, w.size), cellY(w.row));
        editor.open(w.kind, w.options || {}, Qt.rect(at.x, at.y, Look.widgetWidth(w.size), Look.widgetHeight(w.size)));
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

    function edit() {
        hint.shown = false;
        center.editing = true;
    }
    function finishEditing() {
        editor.close();
        center.editing = false;
    }

    WidgetLayout {
        id: layout
        file: "notification-center-widgets.json"
    }
    Component.onCompleted: {
        placed = layout.placed ? layout.widgets : [
            { kind: "clock", column: 1, row: 0, size: "small" },
            { kind: "calendar", column: 0, row: 0, size: "small" }
        ];
    }

    // A press outside the column: it closes, or while editing, the editing ends.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onPressed: center.configuring >= 0 ? editor.close() : center.editing ? center.finishEditing() : center.close()
    }
    Shortcut {
        sequence: "Escape"
        enabled: center.shown
        onActivated: center.configuring >= 0 ? editor.close() : center.editing ? center.finishEditing() : center.close()
    }

    // The widgets' extent, for the buttons under them.
    readonly property real groupBottom: placed.length ? Math.max(...placed.map(w => cellY(w.row) + Look.widgetHeight(w.size))) : 0

    // The notifications, over the widgets.
    NotificationList {
        id: list
        x: center.width - Look.notificationCenterEdge - width + center.offset
        y: Look.notificationCenterTop
        now: center.now
        window: center
        // What room there is above the widgets and their buttons; more scrolls.
        maximumHeight: Math.max(Look.widgetSize, center.height - Look.notificationCenterTop - Look.notificationListBottom
            - center.groupBottom - Look.widgetButtonGap - Look.widgetButtonHeight - Look.notificationClearGap - Look.notificationClearHeight)
        onOpened: center.close()

        // A press between the cards is one in the column, not outside it.
        MouseArea {
            anchors.fill: parent
            z: -1
            acceptedButtons: Qt.AllButtons
        }
    }

    Item {
        id: body

        x: center.width - Look.notificationCenterEdge - width + center.offset
        y: Look.notificationCenterTop + (list.visible ? list.height + Look.notificationListBottom : 0)
        width: Look.notificationCenterWidth
        height: center.groupBottom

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
            model: center.placed

            Item {
                id: widget
                required property var modelData
                required property int index
                readonly property var kind: Catalog.kindOf(modelData.kind)
                readonly property string size: modelData.size || "small"

                visible: kind !== undefined
                x: center.widgetX(modelData.column, size)
                y: center.cellY(modelData.row)
                z: drag.active ? 2 : 1
                width: Look.widgetWidth(size)
                height: Look.widgetHeight(size)

                WidgetFace {
                    kind: widget.modelData.kind
                    size: widget.size
                    now: center.now
                    options: widget.modelData.options || ({})
                    maskInput: false
                }
                // A press on a widget is not one outside the column. While editing, a click
                // on a widget with options opens them.
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.AllButtons
                    onClicked: {
                        if (center.editing && widget.kind !== undefined && widget.kind.editable === true) {
                            center.configure(widget.index);
                        }
                    }
                }

                DragHandler {
                    id: drag
                    enabled: center.editing
                    onActiveChanged: {
                        if (active) {
                            landing.size = widget.size;
                            landing.shown = true;
                        } else {
                            landing.shown = false;
                            const cell = center.nearest(widget.x, widget.y, widget.size);
                            // Put back where it was first, so a move to the same cell is seen.
                            widget.x = Qt.binding(() => center.widgetX(widget.modelData.column, widget.size));
                            widget.y = Qt.binding(() => center.cellY(widget.modelData.row));
                            center.move(widget.index, cell.column, cell.row);
                        }
                    }
                    onCentroidChanged: {
                        if (active) {
                            const cell = center.nearest(widget.x, widget.y, widget.size);
                            landing.x = center.widgetX(cell.column, widget.size);
                            landing.y = center.cellY(cell.row);
                        }
                    }
                }

                // The badge that takes the widget away, at its top left while editing.
                Item {
                    visible: center.editing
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
                        onTapped: center.remove(widget.index)
                    }
                }
            }
        }

        // "Edit Widgets" and the × beside it, centred under the widgets, as on the desktop.
        // While editing, the gallery's Done takes their place.
        Row {
            id: buttons
            x: (parent.width - width) / 2
            y: center.groupBottom + (center.placed.length ? Look.widgetButtonGap : 0)
            spacing: Look.widgetButtonSpacing
            visible: opacity > 0
            opacity: center.editing ? 0 : 1
            Behavior on opacity {
                NumberAnimation {
                    duration: D.Motion.instant
                    easing.type: D.Motion.outCubic
                }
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
                    maskInput: false
                }
                Text {
                    id: editLabel
                    anchors.centerIn: parent
                    text: "Edit Widgets"
                    color: Look.widgetButtonInk
                    font: D.Tokens.subheadlineRegular
                    opacity: editTap.pressed ? 0.6 : 1
                }
                MouseArea {
                    id: editTap
                    anchors.fill: parent
                    onClicked: center.edit()
                }
            }
            // The ×, which closes Notification Center; held over, it offers to clear the
            // notifications.
            Item {
                id: closeButton
                width: Look.widgetButtonHeight
                height: Look.widgetButtonHeight

                WidgetPlate {
                    anchors.fill: parent
                    radius: height / 2
                    fill: Look.widgetButtonFill
                    hairline: Look.widgetButtonHairline
                    rimWidth: 0
                    shadow: false
                    maskInput: false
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
                MouseArea {
                    id: closeTap
                    anchors.fill: parent
                    onClicked: center.close()
                }
                HoverHandler {
                    id: closeHover
                }
            }
        }

        // "Clear All Notifications", offered under the × while the pointer is held over it.
        Item {
            id: hint

            property bool shown: false
            readonly property bool pointed: closeHover.hovered || hintHover.hovered

            x: buttons.x + closeButton.x - Look.notificationClearLeft
            y: buttons.y + buttons.height + Look.notificationClearGap
            width: clearLabel.implicitWidth + 2 * (Look.notificationClearInset + Look.notificationClearPadding)
            height: Look.notificationClearHeight
            visible: opacity > 0
            opacity: shown ? 1 : 0
            // It comes at once and fades going.
            Behavior on opacity {
                NumberAnimation {
                    duration: hint.shown ? 0 : D.Motion.control
                    easing.type: D.Motion.outCubic
                }
            }

            onPointedChanged: {
                if (pointed) {
                    linger.stop();
                    if (!shown && !center.editing) {
                        wait.restart();
                    }
                } else {
                    wait.stop();
                    if (shown) {
                        linger.restart();
                    }
                }
            }
            Timer {
                id: wait
                interval: Look.notificationClearWait
                onTriggered: hint.shown = hint.pointed && !center.editing
            }
            Timer {
                id: linger
                interval: Look.notificationClearLinger
                onTriggered: hint.shown = false
            }

            WidgetPlate {
                anchors.fill: parent
                radius: height / 2
                fill: Look.notificationClearFill
                hairline: Look.widgetButtonHairline
                rimWidth: 0
                maskInput: false
            }
            Rectangle {
                anchors.fill: parent
                anchors.margins: Look.notificationClearInset
                radius: height / 2
                color: Look.menuHighlight
                visible: hintHover.hovered
            }
            Text {
                id: clearLabel
                anchors.centerIn: parent
                text: "Clear All Notifications"
                color: hintHover.hovered ? "white" : Look.notificationClearInk
                font: D.Tokens.bodyRegular
            }
            HoverHandler {
                id: hintHover
            }
            // It clears the notifications, and with none to clear closes Notification
            // Center.
            MouseArea {
                anchors.fill: parent
                enabled: hint.shown
                onClicked: {
                    hint.shown = false;
                    if (notifications.delivered.length > 0) {
                        notifications.clearAll();
                    } else {
                        center.close();
                    }
                }
            }
        }
    }

    // The gallery: the widgets there are, to add, and Done.
    WidgetGallery {
        id: gallery
        // Over the widgets, which may lie where it comes up.
        z: 10
        now: center.now
        // It steps down while a widget's options are open beside the widget.
        shown: center.editing && center.configuring < 0
        destination: "Notification Center"
        onPicked: (kind, size) => center.add(kind, size)
        onDone: center.finishEditing()
        onDragBegan: (kind, size, point, grab) => carrier.begin(kind, size, point, grab)
        onDragMoved: point => carrier.move(point)
        onDragEnded: point => carrier.end(point)
    }
    WidgetCarrier {
        id: carrier
        grid: center
        gallery: gallery
        now: center.now
    }
    // A widget's options, beside it.
    WidgetEditor {
        id: editor
        z: 15
        now: center.now
        onChosen: options => center.setOptions(center.configuring, options)
        onClosed: center.configuring = -1
    }
}
