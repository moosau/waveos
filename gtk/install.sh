#!/bin/sh
# Lets apps that draw their own window buttons be given the WaveOS ones, where the app has
# to be told something machine-wide first. Run as root. Apps pick it up when they are next
# started.
set -eu
here=$(cd "$(dirname "$0")" && pwd)

# Firefox takes a style of the account's own for its title bar (firefox/userChrome.css,
# installed by apply.sh) only if it is told to look for one. It reads what holds for the
# whole machine from here.
install -Dm644 "$here/firefox/policies.json" /etc/firefox/policies/policies.json

# The blue folders (places/, written by places/build.py): a small icon theme the WaveOS icon
# themes stand on before Breeze (system/icons/waveos-app-icons names it), so every app shows
# a folder as WaveOS draws it and not as Breeze does.
theme=/usr/share/icons/WaveOS-places
rm -rf "$theme"
install -Dm644 "$here/places/index.theme" "$theme/index.theme"
install -Dm644 -t "$theme/scalable/places" "$here"/places/scalable/places/*.svg
# And WaveOS's back and forward chevrons, for every GTK app's buttons that name them.
install -Dm644 -t "$theme/symbolic/actions" "$here"/places/symbolic/actions/*.svg
gtk-update-icon-cache --quiet --force "$theme" 2> /dev/null || true
