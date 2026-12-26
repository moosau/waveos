#!/bin/sh
# Gives this account's own copies of launcher entries the WaveOS icons and names. An account
# has such a copy of an app it pinned or edited, and the copy comes before the system's,
# so it would go on showing the icon the app had. Run as the desktop user, after the
# system's icons are installed.
set -eu
own="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
# Where waveos-app-icons writes the entries it changed, each with its new icon or name.
made=/usr/local/share/applications
mark=X-WaveOS-Icon-Entry

# And the launchers the account keeps on its desktop, which are copies too.
desktop=$(xdg-user-dir DESKTOP 2> /dev/null || echo "$HOME/Desktop")

for entry in "$own"/*.desktop "$desktop"/*.desktop; do
    [ -e "$entry" ] || continue
    system="$made/$(basename "$entry")"
    grep -qs "^$mark=" "$system" || continue
    # The app's icon and name are the first of each in an entry; later ones are its actions'.
    for key in Icon Name; do
        value=$(sed -n "s/^$key=//p" "$system" | head -n 1)
        [ -n "$value" ] || continue
        sed -i "0,/^$key=.*/s||$key=$value|" "$entry"
    done
done
[ ! -d "$own" ] || update-desktop-database -q "$own" 2> /dev/null || true

# The icon theme Plasma keeps for the account (kdedefaults, rebuilt from the account's look
# at login) must be WaveOS's, dark or light as the look is. An account that was on
# Kubuntu's look got Breeze's here, and then every app whose icon only WaveOS has showed
# a blank page in the Dock. Put right, and the look moved to WaveOS's own.
config="${XDG_CONFIG_HOME:-$HOME/.config}"
look=$(kreadconfig6 --group KDE --key LookAndFeelPackage 2> /dev/null || true)
case "$look" in
    org.kubuntudark.desktop) kwriteconfig6 --group KDE --key LookAndFeelPackage org.kde.breezedark.desktop ;;
    org.kubuntu*) kwriteconfig6 --group KDE --key LookAndFeelPackage org.kde.breeze.desktop ;;
esac
defaults="$config/kdedefaults/kdeglobals"
if [ -f "$defaults" ]; then
    scheme=$(kreadconfig6 --file "$defaults" --group General --key ColorScheme 2> /dev/null || true)
    case "$scheme" in
        *Dark*) icons=WaveOS-dark ;;
        *) icons=WaveOS ;;
    esac
    if [ "$(kreadconfig6 --file "$defaults" --group Icons --key Theme 2> /dev/null)" != "$icons" ]; then
        kwriteconfig6 --file "$defaults" --group Icons --key Theme "$icons"
        rm -f "${XDG_CACHE_HOME:-$HOME/.cache}/icon-cache.kcache"
        # Programs that are running pick the icons up again.
        dbus-send --session --type=signal /KIconLoader org.kde.KIconLoader.iconChanged int32:0 2> /dev/null || true
    fi
fi
