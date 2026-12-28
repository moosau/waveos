#!/bin/sh
# Test the built module without inheriting the session's settings.
set -eu
repo=$(cd "$(dirname "$0")/../.." && pwd)
build=$(realpath "${1:?component build root}")
home=$(mktemp -d)
trap 'rm -rf "$home"' EXIT
mkdir -p "$home/.config/WaveOS"
run() {
    env -i LANG=C.UTF-8 PATH=/usr/bin:/bin HOME="$home" XDG_CONFIG_HOME="$home/.config" XDG_RUNTIME_DIR="$home" \
        QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software QML_IMPORT_PATH="$build/design/qml" \
        dbus-run-session -- timeout 15 qml6 "$repo/tests/design/Controls.qml" -- "$1"
}
run standard
printf '[KDE]\nAnimationDurationFactor=0\n' > "$home/.config/kdeglobals"
run reduced
printf '[KDE]\nAnimationDurationFactor=1\n' > "$home/.config/kdeglobals"
printf '{"reducedMotion":true}\n' > "$home/.config/WaveOS/prefs.json"
run standard
printf '[General]\nAccentColor=52,199,89\n' > "$home/.config/kdeglobals"
run partial

printf '[WaveOS]\nTextHighlight=#ff2d55\nFolderColor=#34c759\n' > "$home/.config/kdeglobals"
printf '{}\n' > "$home/.config/WaveOS/prefs.json"
run custom
printf '[WaveOS]\nIncreaseContrast=true\n' > "$home/.config/kdeglobals"
run contrast
