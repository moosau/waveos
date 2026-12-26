import QtQuick

// Moves its window when dragged, and zooms it (maximises it, or brings it back) when
// double-clicked: what a title bar or toolbar does with the room between its buttons.
// Put it under the buttons, filling the bar.
Item {
    id: mover

    DragHandler {
        target: null
        grabPermissions: PointerHandler.CanTakeOverFromAnything
        onActiveChanged: if (active && mover.Window.window) mover.Window.window.startSystemMove()
    }
    TapHandler {
        acceptedButtons: Qt.LeftButton
        onDoubleTapped: {
            const w = mover.Window.window;
            if (w) {
                if (w.visibility === Window.Maximized) w.showNormal(); else w.showMaximized();
            }
        }
    }
}
