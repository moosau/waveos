#!/bin/sh
# Check that a built application loads its QML roots. This is a startup check,
# not a substitute for tests/use against a running Wayland session.
set -eu
repo=$(cd "$(dirname "$0")/../.." && pwd)
build=$(realpath "${1:?component build root}")
shift
apps=$(awk '{print $1}' "$repo/core/components.tsv" | paste -sd ' ' -)
components="$apps shell"
[ -f "$build/design/qml/WaveOS/Design/libwaveosdesign.so" ] || {
    echo "Build WaveOS.Design first." >&2
    exit 1
}
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
failed=0
for name in ${*:-$components}; do
    case " $components " in *" $name "*) ;; *) echo "unknown component: $name" >&2; exit 1 ;; esac
    home="$scratch/$name"
    mkdir -p "$home"
    mkdir -m700 "$home/run"
    status=0
    # Detached services started by the private bus inherit the same scratch profile.
    env -i GIO_USE_VFS=local PATH=/usr/bin:/bin HOME="$home" LANG=C.UTF-8 XDG_RUNTIME_DIR="$home/run" \
        XDG_CONFIG_HOME="$home/.config" XDG_DATA_HOME="$home/.local/share" XDG_CACHE_HOME="$home/.cache" \
        DBUS_SYSTEM_BUS_ADDRESS="unix:path=$home/no-system-bus" QT_QPA_PLATFORM=offscreen \
        QML_IMPORT_PATH="$build/design/qml" QT_QUICK_BACKEND=software \
        dbus-run-session -- timeout -k 2 8 "$build/$name/waveos-$name" >"$home/log" 2>&1 || status=$?
    if [ "$status" -ne 124 ] || grep -Eq 'failed to load component|ReferenceError:|TypeError:|is not a type|is not installed|is unavailable|is not defined' "$home/log"; then
        echo "FAILED $name (exit $status)"
        tail -n 40 "$home/log"
        failed=1
    else
        echo "OK $name"
    fi
done
exit "$failed"
