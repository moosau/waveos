// Run in the main desktop while the second one is up. The second desktop fills the
// screen it was given, edge to edge. The main pointer, the main keyboard and the main
// desktop's windows stay on the other screen. @PID@ and @OUTPUT@ are filled in by
// waveos-screens-session.
function screenNamed(name) {
    return workspace.screens.find(candidate => candidate.name === name);
}

function homeScreen() {
    return workspace.screens.find(candidate => candidate.name !== "@OUTPUT@");
}

function place(window) {
    if (window.pid !== @PID@) {
        return;
    }
    const screen = screenNamed("@OUTPUT@");
    if (!screen) {
        return;
    }
    window.onAllDesktops = true;
    window.skipTaskbar = true;
    window.skipSwitcher = true;
    window.skipPager = true;
    try {
        window.keepAbove = true;
        window.noBorder = true;
    } catch (e) {
    }
    try {
        workspace.sendClientToScreen(window, screen);
    } catch (e) {
        window.output = screen;
    }
    window.fullScreen = true;
    if (screen.geometry) {
        window.frameGeometry = screen.geometry;
    }
}

// The window the main keyboard was using before the second desktop took it.
let mainWindow = null;

function rememberMain(window) {
    if (window && window.pid !== @PID@) {
        mainWindow = window;
    }
}

// A click or a key from the main screen must not go into the second one.
function returnMainFocus() {
    if (mainWindow && mainWindow.pid !== @PID@) {
        workspace.activeWindow = mainWindow;
    }
}

function onSecondScreen(window) {
    const screen = screenNamed("@OUTPUT@");
    if (!screen || !screen.geometry || !window.frameGeometry) {
        return false;
    }
    const area = screen.geometry;
    const frame = window.frameGeometry;
    const x = frame.x + frame.width / 2;
    const y = frame.y + frame.height / 2;
    return x >= area.x && x < area.x + area.width && y >= area.y && y < area.y + area.height;
}

// A window of the main desktop that has crossed onto the second screen is sent home.
// Only an app's own windows: the main desktop's wallpaper, panels and lock screen for
// that screen are under the second desktop, and moving them would put them over the
// main one.
function eject(window) {
    if (!window || window.pid === @PID@ || !(window.normalWindow || window.dialog)) {
        return;
    }
    if (window.specialWindow || window.desktopWindow || window.dock || window.moveableAcrossScreens === false) {
        return;
    }
    if (!onSecondScreen(window)) {
        return;
    }
    const home = homeScreen();
    if (!home) {
        return;
    }
    try {
        workspace.sendClientToScreen(window, home);
    } catch (e) {
        window.output = home;
    }
}

// The main pointer can still be moved onto the second screen; a script cannot move it
// back. The second desktop's window manager stops listening to it once that screen has
// a pointer of its own (seat/main.cpp), and a click there is handed back here.
function keepApart() {
    const active = workspace.activeWindow;
    if (active && active.pid === @PID@) {
        returnMainFocus();
    }
    workspace.windowList().forEach(eject);
}

// The screen unplugged: the second desktop is put away rather than closed, with what is
// open on it, and comes back on that screen when it is plugged in again.
function screensChanged() {
    const screen = screenNamed("@OUTPUT@");
    workspace.windowList().forEach(window => {
        if (window.pid !== @PID@) {
            return;
        }
        if (screen) {
            window.minimized = false;
            place(window);
        } else {
            window.fullScreen = false;
            window.minimized = true;
        }
    });
}

workspace.windowList().forEach(window => {
    place(window);
    rememberMain(window);
});
try {
    workspace.screensChanged.connect(screensChanged);
} catch (e) {
}
workspace.windowAdded.connect(window => {
    place(window);
    rememberMain(window);
});
try {
    workspace.windowActivated.connect(window => {
        if (window && window.pid === @PID@) {
            returnMainFocus();
        } else {
            rememberMain(window);
        }
    });
} catch (e) {
}
var keepApartTimer = null;
try {
    keepApartTimer = new QTimer();
    keepApartTimer.interval = 50;
    keepApartTimer.timeout.connect(keepApart);
    keepApartTimer.start();
} catch (e) {
    try {
        workspace.windowActivated.connect(keepApart);
    } catch (e2) {
    }
}
