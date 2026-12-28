#!/bin/bash
# Exercise installed binaries in a private Wayland session on an Xvfb display.
# Capture only this session. No real account files, clock changes or login needed.
set -eu
if [[ ${1:-} != --inside ]]; then
    out=$(realpath -m "${1:?output directory}")
    shift
    mkdir -p "$out"
    testdir=$(mktemp -d)
    trap 'rm -rf "$testdir"' EXIT
    mkdir -p "$testdir"/{home,run}
    chmod 700 "$testdir/run"
    script=$(realpath "$0")
    registry=$(realpath "$(dirname "$0")/../../core/components.tsv")
    if (($# == 0)); then set -- $(cut -f1 "$registry"); fi
    for app; do grep -qFx "$app" <(cut -f1 "$registry") || exit 2; done
    printf '%s\n' "$@" > "$testdir/apps"
    cat > "$testdir/session" <<'EOF'
#!/bin/sh
exec bash "$VISUAL_SCRIPT" --inside
EOF
    chmod 700 "$testdir/session"
    env -i PATH=/usr/bin:/bin LANG=C.UTF-8 HOME="$testdir/home" XDG_RUNTIME_DIR="$testdir/run" \
        VISUAL_CONTRAST="${VISUAL_CONTRAST:-0}" VISUAL_SAMPLES="${VISUAL_SAMPLES:-0}" VISUAL_PANES="${VISUAL_PANES:-0}" VISUAL_SCRIPT="$script" VISUAL_OUT="$out" VISUAL_ROOT="$testdir" \
        VISUAL_THEME="${VISUAL_THEME:-light}" GIO_USE_VFS=local LIBGL_ALWAYS_SOFTWARE=1 \
        DBUS_SYSTEM_BUS_ADDRESS="unix:path=$testdir/no-system-bus" \
        xvfb-run -a -s '-screen 0 1440x900x24 -nolisten tcp' dbus-run-session -- sh -ec '
        export CAPTURE_DISPLAY=$DISPLAY
        exec timeout -k 5 600 kwin_wayland --x11-display "$DISPLAY" --no-lockscreen \
            --width 1440 --height 900 --exit-with-session="$VISUAL_ROOT/session"' >"$out/kwin.log" 2>&1 || true
    test -f "$testdir/passed" || { tail -15 "$out/kwin.log"; exit 1; }
    if [[ ${VISUAL_PANES:-0} == 1 ]] && grep -qx settings "$testdir/apps"; then
        set -- "$@" --pane-manifest /usr/share/waveos/settings-panes.json
    fi
    python3 "$(dirname "$script")/check-captures.py" "$out" "$@"
    exit 0
fi
cd "$VISUAL_OUT"
export XDG_MENU_PREFIX=plasma-
export QT_QPA_PLATFORM=wayland XDG_SESSION_TYPE=wayland XDG_CURRENT_DESKTOP=KDE
export WAVEOS_APPEARANCE="$VISUAL_THEME"
mkdir -p "$HOME/.config/WaveOS" "$HOME/Documents" "$HOME/Pictures"
printf '{"themeMode":"%s"}\n' "$VISUAL_THEME" > "$HOME/.config/WaveOS/prefs.json"
printf '[Icons]\nTheme=WaveOS\n' > "$HOME/.config/kdeglobals"
if [[ $VISUAL_CONTRAST == 1 ]]; then
    printf '[WaveOS]\nIncreaseContrast=true\n' >> "$HOME/.config/kdeglobals"
fi
# Exercise populated libraries without reaching into the logged-in user's files.
if [[ $VISUAL_SAMPLES == 1 ]]; then
    mkdir -p "$HOME"/{Desktop,Downloads,Music,Videos}
    cp /usr/share/waveos/wallpapers/{Wave,photos}/*.jpg "$HOME/Pictures/"
    python3 - <<'PY'
from pathlib import Path
import wave
from PIL import Image
home = Path.home()
with wave.open(str(home / "Music/Silence.wav"), "wb") as sample:
    sample.setparams((1, 2, 16000, 0, "NONE", ""))
    sample.writeframes(bytes(32000 * 15))
images = []
for path in sorted((home / "Pictures").glob("*.jpg")):
    with Image.open(path) as picture:
        picture.thumbnail((1280, 900))
        images.append(picture.convert("RGB"))
images[0].save(home / "Documents/Landscapes.pdf", save_all=True, append_images=images[1:])
PY
fi
shot() {
    DISPLAY=$CAPTURE_DISPLAY python3 "$(dirname "$VISUAL_SCRIPT")/check-captures.py" --grab "$1"
}
plasmashell >plasma.log 2>&1 &
plasma=$!
timeout 30 gdbus wait --session org.kde.plasmashell
sleep 2
qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript '
    for (const p of panels()) p.remove();
    for (const desk of desktops()) {
        desk.wallpaperPlugin = "org.kde.image";
        desk.currentConfigGroup = ["Wallpaper","org.kde.image","General"];
        desk.writeConfig("Image", "file:///usr/share/waveos/wallpapers/Wave/'"$VISUAL_THEME"'.jpg");
    }'
waveos-shell >shell.log 2>&1 &
shell=$!
trap 'kill "$shell" "$plasma" 2>/dev/null || true' EXIT
timeout 40 gdbus wait --session org.waveos.Shell
sleep 6
shot desktop
for action in toggleSearch toggleApps; do
    qdbus6 org.waveos.Shell /Shell "org.waveos.Shell.$action"
    sleep 2
    shot "$action"
    qdbus6 org.waveos.Shell /Shell "org.waveos.Shell.$action"
    sleep 1
done
while read -r app; do
    args=()
    case "$app" in
        preview) args=("/usr/share/waveos/wallpapers/Wave/$VISUAL_THEME.jpg");;
        files) args=("$HOME/Documents");;
    esac
    if [[ $VISUAL_SAMPLES == 1 ]]; then
        case "$app" in
            preview) args=("$HOME/Documents/Landscapes.pdf");;
            files) args=("$HOME");;
        esac
    fi
    "/usr/bin/waveos-$app" "${args[@]}" >"$app.log" 2>&1 &
    pid=$!
    case "$app" in
        store|preview) sleep 12;;  # Network artwork and full-resolution photo decode.
        *) sleep 5;;
    esac
    kill -0 "$pid"
    shot "$app"
    if [[ $app == settings && $VISUAL_PANES == 1 ]]; then
        mkdir -p panes
        python3 - <<'PY' > panes/titles
import json
from pathlib import Path
for entry in json.loads(Path("/usr/share/waveos/settings-panes.json").read_text()):
    print(entry["title"])
PY
        while IFS= read -r title; do
            [[ "$title" != */* && -n "$title" ]]
            qdbus6 org.waveos.Settings /Settings org.waveos.Settings.open "$title"
            sleep 1.2
            kill -0 "$pid"
            shot "panes/$title"
        done < panes/titles
    fi
    kill "$pid"
    wait "$pid" || true
    if grep -Eq 'failed to load component|ReferenceError:|TypeError:|is not a type|is not defined|Binding loop|Unable to assign' "$app.log" shell.log; then
        echo "QML error in $app" >&2
        exit 1
    fi
    echo "$app" >> "$VISUAL_ROOT/checked"
done < "$VISUAL_ROOT/apps"
kill -0 "$shell"
cmp "$VISUAL_ROOT/apps" "$VISUAL_ROOT/checked"
touch "$VISUAL_ROOT/passed"
