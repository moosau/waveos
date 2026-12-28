#!/bin/bash
# Run Orca only on a private bus with synthetic files. Never log the real session.
set -eu
if [[ ${1:-} != --inside ]]; then
    root=$(mktemp -d)
    trap 'rm -rf "$root"' EXIT
    mkdir -m700 "$root/home" "$root/run"
    env -i PATH=/usr/bin:/bin LANG=C.UTF-8 HOME="$root/home" XDG_RUNTIME_DIR="$root/run" \
        CHECK_SCRIPT="$(realpath "$0")" LIBGL_ALWAYS_SOFTWARE=1 DBUS_SYSTEM_BUS_ADDRESS="unix:path=$root/none" \
        xvfb-run -a -s '-screen 0 1440x900x24 -nolisten tcp' dbus-run-session -- sh -ec '
        export CAPTURE_DISPLAY=$DISPLAY
        exec timeout 110 kwin_wayland --x11-display "$DISPLAY" --no-lockscreen --width 1440 --height 900 \
            --exit-with-session="bash $CHECK_SCRIPT --inside"' > "$root/session.log" 2>&1 || true
    grep 'SPEECH OUTPUT:' "$root/home/orca.log" | cut -c1-150 | tail -30
    if ! test -f "$root/home/passed"; then
        tail -12 "$root/session.log"
        exit 1
    fi
    exit 0
fi
[[ -n ${CAPTURE_DISPLAY:-} && -n ${CHECK_SCRIPT:-} ]] || exit 2
cd "$HOME"
export DISPLAY=$CAPTURE_DISPLAY XDG_SESSION_TYPE=wayland QT_QPA_PLATFORM=wayland GDK_BACKEND=wayland
export QT_LINUX_ACCESSIBILITY_ALWAYS_ON=1 XDG_CURRENT_DESKTOP=KDE
mkdir Documents
touch Documents/Alpine.txt Documents/Beach.txt
PYTHONUNBUFFERED=1 orca --debug-file="$HOME/orca.log" &
screenreader=$!
trap 'kill "$screenreader" 2>/dev/null || true' EXIT
# Orca buffers its debug file. Read it only after the interaction.
sleep 8
waveos-files "$HOME/Documents" &
files=$!
sleep 10
window=$(xdotool search --onlyvisible --name 'KDE Wayland Compositor|KWin|Wayland' | head -1)
if [[ -n "$window" ]]; then xdotool windowfocus --sync "$window"; fi
xdotool mousemove 700 470
xdotool key --clearmodifiers --delay 150 Home
sleep 1
xdotool key --clearmodifiers --delay 150 Return
sleep 6
xdotool key Escape
kill "$files"
waveos-preview /usr/share/doc/shared-mime-info/shared-mime-info-spec.pdf &
preview=$!
sleep 10
xdotool keydown Control_L
sleep 0.3
xdotool key f
xdotool keyup Control_L
sleep 4
xdotool type --delay 175 mime
sleep 5
kill "$preview"
kill "$screenreader"
wait "$screenreader" || true
trap - EXIT
grep -iq 'SPEECH OUTPUT:.*Rename Alpine' orca.log
if grep -iq 'SPEECH OUTPUT:.*read only text' orca.log; then exit 1; fi
grep -iq 'SPEECH OUTPUT:.*shared-mime-info' orca.log
if grep -q 'SPEECH OUTPUT:.*KRunner' orca.log; then exit 1; fi
grep -iq 'SPEECH OUTPUT:.*Search' orca.log
touch passed
