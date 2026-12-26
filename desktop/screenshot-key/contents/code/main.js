// The screenshot keys, whose screenshots belong to the shell (shell/ in the repository).
// The window manager is what hears keys wherever the pointer is, so it is asked to hear
// these and tell the shell.

// Where the shell answers on the session bus.
const SHELL = {service: "org.waveos.Shell", path: "/Screenshot", interface: "org.waveos.Screenshot"};

// The keys: Meta+Shift+3 (the whole screen), Meta+Shift+4 (a part of it, or with Space a window)
// and Meta+Shift+5 (the toolbar).
// With Shift held the number keys give "#", "$" and "%", and which of the two spellings
// reaches a shortcut depends on the keyboard handling, so both are asked for; one press can
// then come in as both, and a second call within a moment of the first is taken for the
// same press.
const last = {};
function once(method) {
    return function () {
        const now = Date.now();
        if (now - (last[method] || 0) < 250) {
            return;
        }
        last[method] = now;
        callDBus(SHELL.service, SHELL.path, SHELL.interface, method);
    };
}
const toggle = once("toggleScreenshot");
const whole = once("captureEntireScreen");
const part = once("captureSelection");

registerShortcut("WaveOS Screenshot", "Screenshot and recording options", "Meta+Shift+5", toggle);
registerShortcut("WaveOS Screenshot (%)", "Screenshot and recording options", "Meta+%", toggle);
registerShortcut("WaveOS Screenshot Screen", "Screenshot of the entire screen", "Meta+Shift+3", whole);
registerShortcut("WaveOS Screenshot Screen (#)", "Screenshot of the entire screen", "Meta+#", whole);
registerShortcut("WaveOS Screenshot Selection", "Screenshot of a selected portion or window", "Meta+Shift+4", part);
registerShortcut("WaveOS Screenshot Selection ($)", "Screenshot of a selected portion or window", "Meta+$", part);
// A PC keyboard's Print Screen key opens the toolbar. KDE gives it to
// Spectacle, whose keys WaveOS takes away (desktop/apply-layout.sh, system/hidden-apps).
registerShortcut("WaveOS Screenshot Toolbar (Print)", "Screenshot and recording options", "Print", toggle);
