#!/bin/sh
# Assemble one payload, without running system migration or package scripts.
set -eu
repo=$(cd "$(dirname "$0")/../.." && pwd)
build=$(realpath "${1:?component build root}")
name=${2:?component}
path=$(realpath -m "${3:?absolute staging root}")
[ "$path" != / ] || exit 2
case "$name" in
    design|setup|shell) ;;
    *) cut -f1 "$repo/core/components.tsv" | grep -Fxq -- "$name" || exit 2 ;;
esac
DESTDIR="$path" cmake --install "$build/$name" --prefix /usr
if [ "$name" = shell ]; then
    install -Dm644 "$repo/core/session/plasma/waveos-shell.service" "$path/usr/lib/systemd/user/waveos-shell.service"
    install -Dm644 "$repo/core/session/plasma/waveos-shell-autostart.desktop" "$path/etc/xdg/autostart/waveos-shell.desktop"
fi
