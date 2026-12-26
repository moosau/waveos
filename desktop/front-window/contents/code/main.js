// Tells the shell (shell/ in the repository) which app is in front, for the menu bar's app
// name and menus. The window manager is the one that knows: Plasma's list of tasks, which
// the shell also reads, leaves out dialogs and other windows that belong to a parent, so
// while a Save sheet or a password prompt had the focus the menu bar fell back to
// "Desktop". A dialog's app is the app of the window it belongs to, the
// desktop itself is "Desktop", and the shell's own bar, panels and the Dock change nothing.

// Where the shell answers on the session bus.
const SHELL = {service: "org.waveos.Shell", path: "/FrontWindow", interface: "org.waveos.FrontWindow"};

function tell(desktopFile, appClass, desktop) {
    callDBus(SHELL.service, SHELL.path, SHELL.interface, "report", desktopFile, appClass, desktop);
}

// The window a dialog belongs to, and the one that one belongs to, up to the app's own.
function owner(window) {
    let top = window;
    for (let hops = 0; top && top.transient && top.transientFor && hops < 8; hops++) {
        top = top.transientFor;
    }
    return top;
}

// The shell's own surfaces and the desktop's chrome, which are never the app in front.
function chrome(window) {
    const cls = String(window.resourceClass || "").toLowerCase();
    return window.dock || window.notification || window.criticalNotification || window.onScreenDisplay
        || window.splash || window.popupWindow || cls === "waveos-shell"
        || (cls === "plasmashell" && !window.desktopWindow);
}

function report(window) {
    if (!window || window.desktopWindow) {
        tell("", "", true);
        return;
    }
    if (chrome(window)) {
        return;
    }
    const app = owner(window);
    tell(String(app.desktopFileName || ""), String(app.resourceClass || ""), false);
}

workspace.windowActivated.connect(report);
// When the shell starts again it has to be told; it asks for this by restarting the
// script's report, and the window in front now is told at once.
report(workspace.activeWindow);
