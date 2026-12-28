#!/bin/sh
# Exercise the built shell against KWin on a virtual output. Never attach to
# the caller's session, desktop, home, system bus or Wayland socket.
set -eu
if [ -n "${WAVEOS_TEST_ROOT:-}" ] && [ "${1:-}" = --inside ]; then
    : "${WAVEOS_TEST_ROOT:?}" "${WAVEOS_TEST_BUILD:?}"
    cd "$WAVEOS_TEST_ROOT"
    "$WAVEOS_TEST_BUILD/shell/waveos-shell" >shell.log 2>&1 &
    shell=$!
    trap 'kill "$shell" 2>/dev/null || true' EXIT
    timeout 45 gdbus wait --session org.waveos.Shell
    echo "shell is on the session bus"
    "$WAVEOS_TEST_BUILD/calculator/waveos-calculator" >calculator.log 2>&1 &
    app=$!
    trap 'kill "$app" "$shell" 2>/dev/null || true' EXIT
    sleep 5
    busctl --address="$DBUS_SESSION_BUS_ADDRESS" call org.kde.krunner /org/kde/krunner \
        org.freedesktop.Application ActivateAction 'sava{sv}' Query 1 s calculator 0
    echo "sent Search query"
    sleep 4
    for action in toggleSearch toggleApps toggleApps; do
        echo "calling $action"
        qdbus6 org.waveos.Shell /Shell "org.waveos.Shell.$action"
        sleep 1
    done
    kill -0 "$app"
    kill -0 "$shell"
    qdbus6 | grep -q org.freedesktop.Notifications
    if grep -E 'failed to load component|ReferenceError:|TypeError:|is not a type|is not defined' shell.log calculator.log; then
        exit 1
    fi
    touch passed
    exit 0
fi

repo=$(cd "$(dirname "$0")/../.." && pwd)
build=$(realpath "${1:?component build directory}")
testdir=$(mktemp -d)
trap 'rm -rf "$testdir"' EXIT
mkdir -p "$testdir/home" "$testdir/run" "$testdir/data/applications"
chmod 700 "$testdir/run"
sed "s|^Exec=.*|Exec=$build/shell/waveos-shell|" "$repo/desktop/shell/waveos-shell.desktop" \
    > "$testdir/data/applications/waveos-shell.desktop"
cat > "$testdir/session" <<'EOF'
#!/bin/sh
exec sh "$WAVEOS_TEST_SCRIPT" --inside
EOF
chmod 700 "$testdir/session"
env -i GIO_USE_VFS=local PATH=/usr/bin:/bin HOME="$testdir/home" LANG=C.UTF-8 XDG_RUNTIME_DIR="$testdir/run" \
    XDG_DATA_HOME="$testdir/data" XDG_SESSION_TYPE=wayland WAVEOS_TEST_ROOT="$testdir" \
    WAVEOS_TEST_BUILD="$build" WAVEOS_TEST_SCRIPT="$repo/tools/build/virtual-session.sh" DBUS_SYSTEM_BUS_ADDRESS="unix:path=$testdir/no-system-bus" \
    QML_IMPORT_PATH="$build/design/qml" LIBGL_ALWAYS_SOFTWARE=1 \
    dbus-run-session -- timeout -k 5 100 kwin_wayland --virtual --no-lockscreen \
        --width 1280 --height 800 --exit-with-session="$testdir/session" >"$testdir/kwin.log" 2>&1 || true
if [ ! -e "$testdir/passed" ]; then
    for log in "$testdir"/*.log; do
        echo "$log" >&2
        tail -n 20 "$log" >&2
    done
    exit 1
fi
echo "OK virtual KWin, shell, calculator, Search and app launcher"
