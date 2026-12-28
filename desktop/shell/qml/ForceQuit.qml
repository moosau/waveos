import QtQuick
import QtQuick.Templates as T
import org.kde.layershell as LayerShell
import org.kde.taskmanager as TaskManager
import WaveOS.Design as D
import WaveOSShell

// The Force Quit Applications window, as the design's: the apps that are running, each with
// its icon, one of them chosen, and Force Quit, which ends the chosen one at once. It comes
// for ⌃⌥⎋ (Machine) and for "Force Quit…" in the system menu while no app is
// in front. It is a window drawn by the shell (a layer of its own in the middle of the
// screen, with a window's title bar, corners and shadow), not one the window manager
// lists: the menu bar keeps the app that was in front, and no app named after the shell
// turns up in it or in the Dock.
Window {
    id: window

    // The apps, one row each, by name: {pid, name, icon}.
    readonly property var apps: {
        const seen = {};
        const rows = [];
        for (let i = 0; i < running.count; i++) {
            const task = running.objectAt(i);
            if (!task || task.pid <= 0 || seen[task.pid] || task.name.length === 0) {
                continue;
            }
            seen[task.pid] = true;
            rows.push({ pid: task.pid, name: task.name, icon: window.iconFor(task.appId) });
        }
        rows.sort((a, b) => a.name.localeCompare(b.name));
        return rows;
    }
    // The pid of the app chosen in the list.
    property int chosen: -1
    readonly property int chosenRow: apps.findIndex(app => app.pid === chosen)

    // Opens it, with the app in front chosen if there is one (`front`, by name).
    function openFor(front) {
        const app = apps.find(row => row.name === front) ?? apps[0];
        chosen = app ? app.pid : -1;
        visible = true;
        requestActivate();
        list.forceActiveFocus();
    }
    function dismiss() {
        visible = false;
    }
    // Ends the app chosen, as Force Quit does on WaveOS; the next one along is chosen then.
    function forceQuit() {
        if (chosenRow < 0) {
            return;
        }
        const next = apps[chosenRow + 1] ?? apps[chosenRow - 1];
        machine.forceQuit(chosen);
        chosen = next ? next.pid : -1;
    }
    function iconFor(appId) {
        const id = appId.replace(/\.desktop$/, "").toLowerCase();
        for (const app of catalog.all) {
            if (app.id.replace(/\.desktop$/, "").toLowerCase() === id) {
                return app.icon;
            }
        }
        return "application-x-executable";
    }

    readonly property real room: Look.forceQuitShadowRoom
    width: Look.forceQuitWidth + 2 * room
    height: panel.height + 2 * room
    visible: false
    color: "transparent"
    title: "Force Quit Applications"

    // In the middle of the screen, over the windows, taking the keys when it is used.
    LayerShell.Window.scope: "waveos-force-quit"
    LayerShell.Window.layer: LayerShell.Window.LayerTop
    LayerShell.Window.anchors: LayerShell.Window.AnchorNone
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityOnDemand

    // Escape closes it wherever the keys' focus is in it, as Return ends the app chosen.
    Shortcut {
        sequence: "Esc"
        onActivated: window.dismiss()
    }
    Shortcut {
        sequences: ["Return", "Enter"]
        onActivated: window.forceQuit()
    }

    Apps {
        id: catalog
    }
    // Every app with a window, wherever its window is: on any screen or desktop, and
    // minimised ones too.
    TaskManager.TasksModel {
        id: tasks
        filterByScreen: false
        filterByVirtualDesktop: false
        filterByActivity: false
        groupMode: TaskManager.TasksModel.GroupDisabled
    }
    Instantiator {
        id: running
        model: tasks
        delegate: QtObject {
            required property var model
            readonly property int pid: model.AppPid ?? 0
            readonly property string name: model.AppName ?? ""
            readonly property string appId: model.AppId ?? ""
        }
    }

    // The window's shadow and body: the design's window corners and shadow, the window's
    // own background. The glass's backdrop under it only marks where the window takes
    // presses: the room for the shadow lets them through to what is under it.
    D.KitShadow {
        anchors.fill: panel
        radius: panel.radius
        shadows: D.Tokens.windowShadow
    }
    D.GlassBackdrop {
        anchors.fill: panel
        radius: panel.radius
        active: true
        maskInput: true
    }
    D.SquircleRect {
        id: panel
        radius: Look.forceQuitRadius
        x: window.room
        y: window.room
        width: Look.forceQuitWidth
        height: body.y + body.height + Look.forceQuitPadding
        color: D.Tokens.colors.windowBackground

        // The title bar: the traffic lights, of which only the red one works, and the
        // title in the middle.
        D.WindowControls {
            x: Look.forceQuitControlsInset
            y: (Look.forceQuitTitleHeight - height) / 2
            acts: false
            minimizable: false
            zoomable: false
            windowActive: window.active
            onCloseClicked: window.dismiss()
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            height: Look.forceQuitTitleHeight
            verticalAlignment: Text.AlignVCenter
            text: window.title
            color: window.active ? D.Tokens.colors.labelsPrimary : D.Tokens.colors.labelsTertiary
            font.pixelSize: D.Tokens.windowLooks.utilityPanel.titleFont.size
            font.weight: D.Tokens.windowLooks.utilityPanel.titleFont.weight
        }
        // The title bar moves the window no more than WaveOS's moves its own anywhere it
        // matters: it stays in the middle.

        Column {
            id: body
            x: Look.forceQuitPadding
            y: Look.forceQuitTitleHeight + Look.forceQuitTextTop
            width: parent.width - 2 * Look.forceQuitPadding
            spacing: Look.forceQuitSpacing

            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                text: "If an app doesn’t respond for a while, select its name and click Force Quit."
                color: D.Tokens.colors.labelsPrimary
                font: D.Tokens.bodyRegular
                lineHeight: D.Tokens.bodyRegularLineHeight
                lineHeightMode: Text.FixedHeight
            }

            // The apps, in a white box with a hairline round it.
            Rectangle {
                width: parent.width
                height: Look.forceQuitListHeight
                color: D.Tokens.colors.fieldFill
                border.width: 1
                border.color: D.Tokens.colors.separatorVibrant
                radius: Look.forceQuitListRadius
                clip: true

                ListView {
                    id: list
                    anchors.fill: parent
                    anchors.margins: Look.forceQuitListInset
                    boundsBehavior: Flickable.StopAtBounds
                    model: window.apps
                    currentIndex: window.chosenRow
                    focus: true
                    T.ScrollBar.vertical: D.ScrollBar { windowActive: window.active }

                    Keys.onUpPressed: if (window.chosenRow > 0) window.chosen = window.apps[window.chosenRow - 1].pid
                    Keys.onDownPressed: if (window.chosenRow < window.apps.length - 1) window.chosen = window.apps[window.chosenRow + 1].pid

                    delegate: Item {
                        id: row
                        required property var modelData
                        required property int index
                        readonly property bool picked: row.modelData.pid === window.chosen
                        width: list.width
                        height: Look.forceQuitRowHeight

                        // The chosen row: the accent while the window is in use, grey in
                        // another, as a list's selection is.
                        Rectangle {
                            anchors.fill: parent
                            radius: Look.forceQuitRowRadius
                            visible: row.picked
                            color: window.active ? D.Tokens.colors.accent : D.Tokens.colors.fillsVibrantSecondary
                        }
                        Image {
                            id: icon
                            x: Look.forceQuitRowPadding
                            anchors.verticalCenter: parent.verticalCenter
                            width: Look.forceQuitIconSize
                            height: Look.forceQuitIconSize
                            sourceSize: Qt.size(2 * width, 2 * height)
                            source: "image://icon/" + row.modelData.icon
                        }
                        Text {
                            anchors.left: icon.right
                            anchors.leftMargin: Look.forceQuitIconGap
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            elide: Text.ElideRight
                            text: row.modelData.name
                            textFormat: Text.PlainText
                            color: row.picked && window.active ? D.Tokens.colors.labelsWhite : D.Tokens.colors.labelsPrimary
                            font: D.Tokens.bodyRegular
                        }
                        TapHandler {
                            onTapped: window.chosen = row.modelData.pid
                            onDoubleTapped: {
                                window.chosen = row.modelData.pid;
                                window.forceQuit();
                            }
                        }
                    }
                }
            }

            // Where the window comes from, and the button.
            Item {
                width: parent.width
                height: Math.max(hint.height, button.height)

                Text {
                    id: hint
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - button.width - Look.forceQuitSpacing
                    wrapMode: Text.WordWrap
                    text: "You can open this window by pressing Control‑Option‑Escape."
                    color: D.Tokens.colors.labelsSecondary
                    font: D.Tokens.subheadlineRegular
                    lineHeight: D.Tokens.subheadlineRegularLineHeight
                    lineHeightMode: Text.FixedHeight
                }
                D.PushButton {
                    id: button
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    style: D.PushButton.Preferred
                    windowActive: window.active
                    enabled: window.chosenRow >= 0
                    text: "Force Quit"
                    // The arrows go on moving through the list after it is pressed.
                    focusPolicy: Qt.NoFocus
                    onClicked: window.forceQuit()
                }
            }
        }
    }
}
