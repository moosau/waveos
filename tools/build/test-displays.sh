#!/bin/bash
# Start two virtual outputs in one private KWin session, then change the scale of one.
set -eu
if [[ ${1:-} != --inside ]]; then
    output=$(realpath -m "${1:?capture directory}")
    mkdir -p "$output"
    dir=$(mktemp -d)
    trap 'rm -rf "$dir"' EXIT
    mkdir -m700 "$dir/home" "$dir/run"
    env -i PATH=/usr/bin:/bin LANG=C.UTF-8 HOME="$dir/home" XDG_RUNTIME_DIR="$dir/run" \
        GIO_USE_VFS=local GIO_USE_VOLUME_MONITOR=unix OUT="$output" SCRIPT="$(realpath "$0")" DBUS_SYSTEM_BUS_ADDRESS="unix:path=$dir/none" \
        LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a -s '-screen 0 2400x950x24 -nolisten tcp' dbus-run-session -- sh -ec '
        export CAPTURE_DISPLAY=$DISPLAY
        exec timeout 140 kwin_wayland --x11-display "$DISPLAY" --no-lockscreen --output-count 2 --width 1160 --height 870 --exit-with-session="bash $SCRIPT --inside"' > "$output/session.log" 2>&1 || true
    test -f "$dir/home/passed" || { tail -15 "$output/session.log"; exit 1; }
    echo 'Two outputs, three Dock positions and notification inhibition verified'
    exit 0
fi
[[ -n ${CAPTURE_DISPLAY:-} && -n ${SCRIPT:-} ]] || exit 2
cd "$HOME"
export QT_QPA_PLATFORM=wayland XDG_SESSION_TYPE=wayland XDG_CURRENT_DESKTOP=KDE XDG_MENU_PREFIX=plasma-
mkdir -p .config Documents
kscreen-doctor -o > "$OUT/outputs"
kscreen-doctor output.2.scale.1.25
sleep 1
kscreen-doctor -o > "$OUT/scaled"
[[ $(grep -c 'Output:' "$OUT/scaled") == 2 ]]
grep -q 'Scale:.*1\.25' "$OUT/scaled"
export DISPLAY=$CAPTURE_DISPLAY
xwininfo -root -tree > "$OUT/windows"
mapfile -t windows < <(awk '/1160x870/ {print $1}' "$OUT/windows")
if (( ${#windows[@]} >= 2 )); then
    xdotool windowmove "${windows[0]}" 0 0
    xdotool windowmove "${windows[1]}" 1180 0
fi
pins=$(printf 'applications:%s,' $(cd /usr/share/applications && ls org.waveos.*.desktop))
for edge in left right bottom; do
    printf '[General]\nposition=%s\nlaunchers=%s\niconSize=128\nmagnification=100\n' "$edge" "${pins%,}" > .config/waveosdockrc
    waveos-shell > "$OUT/$edge.log" 2>&1 &
    shell=$!
    timeout 30 gdbus wait --session org.waveos.Shell
    sleep 7
    if [[ "$edge" == left ]]; then
        python3 - <<'PY' > "$OUT/inhibition"
import dbus, time
name = "org.freedesktop.Notifications"
path = "/org/freedesktop/Notifications"
def server(bus):
    return bus.get_object(name, path)
watch = dbus.Interface(server(dbus.SessionBus()), "org.freedesktop.DBus.Properties")
def inhibited():
    return bool(watch.Get(name, "Inhibited"))
assert not inhibited()
a = dbus.SessionBus(private=True)
b = dbus.SessionBus(private=True)
first = dbus.Interface(server(a), name)
second = dbus.Interface(server(b), name)
cookie = first.Inhibit("test", "first", {})
other = second.Inhibit("test", "second", {})
assert inhibited()
first.UnInhibit(cookie)
assert inhibited()
first.UnInhibit(other)
assert inhibited()
b.close()
for _ in range(30):
    if not inhibited(): break
    time.sleep(0.1)
print("Released after disconnect", not inhibited())
PY
    fi
    kill -0 "$shell"
    python3 -c 'from PIL import ImageGrab; import os,sys; ImageGrab.grab(xdisplay=os.environ["DISPLAY"]).save(sys.argv[1])' "$OUT/$edge.png"
    kill "$shell"
    wait "$shell" || true
done
python3 - "$OUT" <<'PY'
from pathlib import Path
from PIL import Image
import sys
from itertools import groupby
for edge in ("left", "right", "bottom"):
    image = Image.open(Path(sys.argv[1]) / (edge + ".png")).convert("L")
    if sum(image.histogram()[90:]) < 2000:
        raise SystemExit("blank " + edge)
    if edge == "left":
        # On the empty background, the vertical plate and calendar must
        # occupy separate horizontal runs well below the menu bar.
        band = image.crop((0, 90, image.width, 150))
        occupied = [bool(band.crop((x, 0, x + 1, band.height)).getbbox())
                    for x in range(band.width)]
        runs = [len(list(cols)) for painted, cols in groupby(occupied) if painted]
        if len(runs) < 2 or not (10 < runs[0] < 130 and runs[1] >= 150):
            raise SystemExit(f"Dock and calendar are not separated: {runs}")
PY
grep -q 'Released after disconnect True' "$OUT/inhibition"
touch passed
