#!/bin/sh
# One account's part of forget-mos/install.sh: what MOS kept for it moves to WaveOS's
# names, and the desktop's settings that named MOS's looks name WaveOS's. Run as the
# account itself, never as root (install.sh does it with runuser): every file it changes
# is the account's own, and a link the account made cannot lead anywhere else.
#   account.sh <home>
set -eu
home=$1
home_real=$(readlink -f "$home")

# Whether `path` sits inside the account's own home, once the folder holding it is
# resolved: a folder that is a link out of the home fails this.
inside_home() {
    parent=$(readlink -f "$(dirname "$1")" 2> /dev/null) || return 1
    case "$parent/" in
        "$home_real"/*) return 0 ;;
    esac
    return 1
}

# Its own folders: moved, and left behind as links for what of the session is still
# running; waveos-forget-mos takes the links away later.
move() {
    old=$1
    new=$2
    [ -d "$old" ] && [ ! -L "$old" ] || return 0
    # Never through a link, and only into a folder of the account's own.
    [ ! -L "$new" ] && inside_home "$new" || return 0
    if [ -e "$new" ]; then
        [ -d "$new" ] || return 0
        cp -an "$old/." "$new/"
        rm -rf "$old"
    else
        mv "$old" "$new"
    fi
    ln -s "$(basename "$new")" "$old"
}
move "$home/.config/mos" "$home/.config/waveos"
move "$home/.local/share/mos" "$home/.local/share/waveos"

config=$home/.config/waveos
if [ -d "$config" ] && [ ! -L "$config" ] && inside_home "$config/waveos"; then
    # The apps' own settings files are named for their program.
    for file in "$config"/mos-*.conf; do
        [ -f "$file" ] && [ ! -L "$file" ] || continue
        target="$config/waveos-${file##*/mos-}"
        [ -e "$target" ] || [ -L "$target" ] || mv "$file" "$target"
    done
    # Paths and names written into them: the wallpaper chosen, Search's apps.
    for file in "$config"/*.conf "$config"/*.json; do
        [ -f "$file" ] && [ ! -L "$file" ] || continue
        sed -i -e 's#/usr/share/mos/#/usr/share/waveos/#g' -e 's#/\.local/share/mos/#/.local/share/waveos/#g' \
            -e 's#org\.mos\.#org.waveos.#g' -e 's#mos-settings\.desktop#waveos-settings.desktop#g' "$file" || true
    done
fi

# The desktop's settings that name MOS's looks, frame, profiles and scripts.
# A file that is a link, or lies outside the home through one, is left alone.
edit() {
    file=$1
    shift
    if [ -f "$file" ] && [ ! -L "$file" ] && inside_home "$file"; then
        sed -i -E "$@" "$file" || true
    fi
    return 0
}
for file in "$home/.config/kdeglobals" "$home/.config/kdedefaults/kdeglobals"; do
    edit "$file" -e 's/^ColorScheme=MOS(Light|Dark)$/ColorScheme=WaveOS\1/' -e 's/^Theme=MOS(-dark)?$/Theme=WaveOS\1/'
done
for file in "$home/.config/kwinrc" "$home/.config/kdedefaults/kwinrc"; do
    edit "$file" -e 's/^library=org\.mos\.decoration$/library=org.waveos.decoration/' -e 's/^theme=MOS$/theme=WaveOS/' \
        -e 's/^mos([-_])/waveos\1/'
done
edit "$home/.config/konsolerc" -e 's/MOS(Light|Dark)\.profile/WaveOS\1.profile/g' -e 's/MOS (Light|Dark)/WaveOS \1/g'
edit "$home/.config/mimeapps.list" -e 's/org\.mos\./org.waveos./g'
edit "$home/.config/kglobalshortcutsrc" -e 's/^\[mos-shell\]$/[waveos-shell]/' -e 's/^mos-volume/waveos-volume/' \
    -e 's/^MOS Spotlight/WaveOS Search/' -e 's/^MOS Screenshot/WaveOS Screenshot/'
for file in "$home"/.local/share/applications/*.desktop "$home"/Desktop/*.desktop; do
    edit "$file" -e 's/^Icon=mos-app-/Icon=waveos-app-/' -e 's/^Exec=mos-/Exec=waveos-/'
done
for profile in "$home"/.local/share/konsole/MOS*.profile; do
    [ -f "$profile" ] && [ ! -L "$profile" ] && inside_home "$profile" || continue
    edit "$profile" -e 's/MOS(Light|Dark)/WaveOS\1/g' -e 's/MOS (Light|Dark)/WaveOS \1/g' -e 's#/konsole/MOS\.bashrc#/konsole/WaveOS.bashrc#'
    renamed="${profile%/*}/WaveOS${profile##*/MOS}"
    if [ ! -e "$renamed" ] && [ ! -L "$renamed" ]; then
        mv "$profile" "$renamed"
    fi
done

# The window buttons of GTK apps and Firefox: the new ones are put in place by apply.sh
# at the next login; the old ones, and the line that loaded them, go.
for gtk in "$home"/.config/gtk-3.0 "$home"/.config/gtk-4.0 "$home"/snap/*/current/.config/gtk-3.0 "$home"/snap/*/current/.config/gtk-4.0; do
    [ -d "$gtk" ] && [ ! -L "$gtk" ] && inside_home "$gtk/x" || continue
    rm -rf "$gtk/mos.css" "$gtk/mos-buttons"
    edit "$gtk/gtk.css" -e "/^@import 'mos\.css';$/d"
done
for chrome in "$home"/.mozilla/firefox/*/chrome "$home"/snap/firefox/common/.mozilla/firefox/*/chrome; do
    if [ -d "$chrome" ] && [ ! -L "$chrome" ] && inside_home "$chrome/x"; then
        rm -rf "$chrome/mos-buttons"
    fi
done
exit 0
