#!/bin/sh
set -eu
home=$(mktemp -d)
trap 'rm -rf "$home"' EXIT
env -i HOME="$home" XDG_RUNTIME_DIR="$home" XDG_DATA_HOME="$home/data" PATH=/usr/bin:/bin \
    DBUS_SYSTEM_BUS_ADDRESS="unix:path=$home/disabled" WAVEOS_PRIVATE_KEYRING=1 \
    dbus-run-session -- sh -ec '
        printf fixture | gnome-keyring-daemon --unlock --components=secrets
        gnome-keyring-daemon --start --components=secrets
        exec "$1"
    ' sh "$1"
