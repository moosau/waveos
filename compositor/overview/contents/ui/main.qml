import QtQuick
import org.kde.kwin as KWinComponents

// Overview and App Windows, as WaveOS has them, in place of KWin's Overview: ⌃↑
// (or the keyboard's Overview key, or a hot corner) spreads out every window of the
// desktop in use under a bar of the desktops; ⌃↓ spreads out only the front app's windows.
// A click on a window brings it forward; Escape, the same key again, or a click on the
// wallpaper goes back. Each screen has its own view (ScreenView.qml).
//
// F3 opens it too, as WaveOS's keyboard gives Overview that key.

KWinComponents.SceneEffect {
    id: effect

    // Shown, and arranged (the windows spread out, or going back to where they are).
    property bool activated: false
    // "all" for Overview, "app" for App Windows.
    property string mode: "all"
    // How long the windows take to spread out and to go back: 0.3 s, as Overview's.
    readonly property int animationDuration: 300

    // What the delegates of KWin's own window layout (ExpoCell) ask their effect for.
    property bool gestureInProgress: false
    property real partialActivationFactor: activated ? 1 : 0
    function checkItemDraggedOutOfScreen(item) {}
    function checkItemDroppedOutOfScreen(pos, item) {}

    // Made here, where the effect keeps it. Made by Qt.createComponent, nothing kept it: it went
    // when memory was next cleared, and Overview opened no more until the next login.
    delegate: Component {
        ScreenView {}
    }

    Instantiator {
        model: effect.configuration.BorderActivate
        KWinComponents.ScreenEdgeHandler {
            mode: KWinComponents.ScreenEdgeHandler.Pointer
            edge: modelData
            onActivated: effect.toggle("all")
        }
    }
    Instantiator {
        model: effect.configuration.TouchBorderActivate
        KWinComponents.ScreenEdgeHandler {
            mode: KWinComponents.ScreenEdgeHandler.Touch
            edge: modelData
            onActivated: effect.toggle("all")
        }
    }

    KWinComponents.ShortcutHandler {
        name: "WaveOS Overview"
        text: "Overview"
        sequence: "Ctrl+Up"
        onActivated: effect.toggle("all")
    }
    KWinComponents.ShortcutHandler {
        name: "WaveOS Overview (F3)"
        text: "Overview, from F3"
        sequence: "F3"
        onActivated: effect.toggle("all")
    }
    // The Overview key of keyboards that have one.
    KWinComponents.ShortcutHandler {
        name: "WaveOS Overview (key)"
        text: "Overview, from the keyboard's own key"
        sequence: "Launch (C)"
        onActivated: effect.toggle("all")
    }
    KWinComponents.ShortcutHandler {
        name: "WaveOS App Windows"
        text: "App Windows: the front app's windows"
        sequence: "Ctrl+Down"
        onActivated: effect.toggle("app")
    }

    Timer {
        id: hideTimer
        interval: effect.animationDuration
        onTriggered: effect.visible = false
    }

    function toggle(which) {
        if (activated && mode === which) {
            deactivate();
        } else if (activated) {
            mode = which;
        } else {
            activate(which);
        }
    }
    function activate(which) {
        if (activated || hideTimer.running) {
            return;
        }
        mode = which;
        visible = true;
        activated = true;
    }
    function deactivate() {
        if (!activated) {
            return;
        }
        activated = false;
        hideTimer.start();
    }
}
