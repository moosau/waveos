#!/bin/bash
# Exercise the real first-save wizard on KDE Wallet 6, with a throwaway home.
# The synthetic password is typed only into an isolated X server.
set -eu
binary=$(realpath "${1:?path to tests/unit passwords executable}")
home=$(mktemp -d)
trap 'rm -rf "$home"' EXIT
mkdir -p "$home/.config"
printf '[Wallet]\nEnabled=true\nFirst Use=false\nPrompt on Open=false\n[org.freedesktop.secrets]\napiEnabled=true\n' > "$home/.config/kwalletrc"
env -i HOME="$home" XDG_RUNTIME_DIR="$home" XDG_DATA_HOME="$home/data" \
    LANG=C.UTF-8 PATH=/usr/bin:/bin WAVEOS_PRIVATE_KEYRING=1 \
    DBUS_SYSTEM_BUS_ADDRESS="unix:path=$home/disabled" \
    timeout 90 xvfb-run -a -s '-screen 0 1280x1024x24 -nolisten tcp' dbus-run-session -- bash -ec '
    kwalletd6 &
    timeout 15 gdbus wait --session org.freedesktop.secrets
    busctl --user --no-pager list | grep "^org.freedesktop.secrets .*ksecretd"
    "$1" roundTrip &
    test_pid=$!
    # The fixture has no GPG identity. Use the first radio button on the wizard.
    sleep 4
    xdotool mousemove 505 425 click 1 key Return
    timeout 15 xdotool search --sync --onlyvisible --name "KDE Wallet Service" >/dev/null
    sleep 1
    xdotool type fixture
    xdotool key Tab
    xdotool type fixture
    xdotool key Return
    wait "$test_pid"
' sh "$binary"
