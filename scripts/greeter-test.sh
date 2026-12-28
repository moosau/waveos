#!/bin/sh
# Runs the login interface from this checkout in SDDM's test mode, inside the running
# desktop session, so QML changes can be tried without rebuilding or logging out.
# Run in the VM as the desktop user. Uses the installed (patched) greeter.
set -eu
interface="$(cd "$(dirname "$0")/.." && pwd)/system/login/interface"

# Borrow the display and bus of the running session; an SSH shell has neither.
shell_pid=$(pgrep -u "$(id -u)" -x plasmashell | head -n 1)
eval "$(tr '\0' '\n' < "/proc/$shell_pid/environ" \
    | grep -E '^(DISPLAY|WAYLAND_DISPLAY|XAUTHORITY|XDG_RUNTIME_DIR|DBUS_SESSION_BUS_ADDRESS)=' \
    | sed 's/^/export /')"

pkill -x sddm-greeter-qt || true
export QML2_IMPORT_PATH="$interface/components/" QT_QPA_PLATFORM=wayland
setsid nohup sddm-greeter-qt6 --test-mode --theme "$interface" > /tmp/greeter.log 2>&1 < /dev/null &
