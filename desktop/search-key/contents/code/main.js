// The key that opens Search, which belongs to the shell (shell/ in the repository).
// The window manager is what hears keys wherever the pointer is, so it is asked to hear
// this one and tell the shell.

// The key: Meta+Space.
const KEY = "Meta+Space";
// Where the shell answers on the session bus.
const SHELL = {service: "org.waveos.Shell", path: "/Shell", interface: "org.waveos.Shell"};

// And Alt+Space: on a PC keyboard Alt is the key beside the space bar, so both open Search.
// It was KDE's own launcher's
// (KRunner), which desktop/apply-layout.sh takes it from.
const SECOND_KEY = "Alt+Space";

const open = () => callDBus(SHELL.service, SHELL.path, SHELL.interface, "toggleSearch");
registerShortcut("WaveOS Search", "Search", KEY, open);
registerShortcut("WaveOS Search (Alt)", "Search, from the key beside the space bar", SECOND_KEY, open);
