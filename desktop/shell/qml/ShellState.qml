pragma Singleton
import QtQuick

// What one window of the shell needs to know of another's: they are loaded apart, so
// they meet only here.
QtObject {
    // Visible Dock footprint in logical pixels, excluding temporary hover zoom.
    property vector3d dockInsets: Qt.vector3d(0, 0, 0) // left, right, bottom
    // Includes the closing transition so the widgets behind the panel stay hidden.
    property bool notificationCenterShown: false
    // The windows put away by Hide (or Hide Others, or for the widgets' gallery), by the
    // window manager's name for each. WaveOS's hidden windows are just gone, until their app is
    // chosen; one that was minimized is in the Dock.
    property var hiddenWindows: ({})
    function hide(window) {
        const all = Object.assign({}, hiddenWindows);
        all[window] = true;
        hiddenWindows = all;
    }
    function unhide(window) {
        if (hiddenWindows[window]) {
            const all = Object.assign({}, hiddenWindows);
            delete all[window];
            hiddenWindows = all;
        }
    }
    // Control Center's Start Screen Saver was pressed; the screen saver starts.
    signal screenSaverWanted()
}
