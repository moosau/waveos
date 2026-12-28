#!/bin/sh
# Rapid navigation through dynamically loaded Settings controls on an isolated bus.
set -eu
if [ "${1:-}" != --private ]; then
    home=$(mktemp -d)
    trap 'rm -rf "$home"' EXIT
    env -i PATH=/usr/bin:/bin LANG=C.UTF-8 HOME="$home" XDG_RUNTIME_DIR="$home" \
        QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software XDG_MENU_PREFIX=plasma- \
        DBUS_SYSTEM_BUS_ADDRESS="unix:path=$home/no-system-bus" \
        timeout 150 dbus-run-session -- sh "$0" --private
    exit 0
fi
test "$HOME" = "$XDG_RUNTIME_DIR"
waveos-settings &
pid=$!
trap 'kill "$pid" 2>/dev/null || true' EXIT
timeout 20 gdbus wait --session org.waveos.Settings
for round in $(seq 1 20); do
    for pane in Appearance 'Desktop & Dock' 'Default Apps'; do
        qdbus6 org.waveos.Settings /Settings org.waveos.Settings.open "$pane"
        kill -0 "$pid"
    done
done
echo "60 Settings pane requests completed"
