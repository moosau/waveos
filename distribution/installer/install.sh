#!/bin/sh
# Makes the installer WaveOS's: its name, its pictures and its pages, in place of the ones
# the installer's own settings package gives it. Run as root, on a system that has the
# installer (Calamares) and that package installed: iso/build.sh does, in the copy of the
# system that goes on the disc.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../.." && pwd)

settings=/etc/calamares
branding="$settings/branding/waveos"
# The wallpaper the system is installed with: the installer's pages are drawn over it.
wallpaper=/usr/share/waveos/wallpapers/Wave/dark.jpg
# The entry that starts the installer, as its settings package installs it, and WaveOS's.
entry=/usr/share/applications/kubuntu-calamares.desktop
ours=/usr/share/applications/waveos-installer.desktop
version=$(cat "$repo/VERSION")

# The steps whose page is one of ours. The installer has two forms of each: one drawn
# with widgets, and one, named with a "q" after it, that shows a page handed to it. The
# second is used, with the settings the first had.
OUR_PAGES="welcome locale keyboard users summary finished"
# Steps of the settings package that are for Kubuntu's own disc and have no place here:
# the page that offers extra software and what carries its choices out, and two that
# reach for a list of packages on the disc, which WaveOS's disc does not have. The second
# of those stopped an install at its very end.
DROPPED_STEPS="pkgselect contextualprocess@pkgselect_action contextualprocess@pkgselect_snap_action
               contextualprocess@before_bootloader shellprocess@rmcdrom"

[ -f "$settings/settings.conf" ] || { echo "the installer is not installed here" >&2; exit 1; }
# Kept as its package wrote it, so that this can be run again.
[ -f "$settings/settings.conf.stock" ] || cp "$settings/settings.conf" "$settings/settings.conf.stock"
cp "$settings/settings.conf.stock" "$settings/settings.conf"

rm -rf "$branding"
install -d "$branding"
cp "$here"/branding/* "$branding/"
python3 "$here/build.py" "$(readlink -f "$wallpaper")" "$branding"
sed -i "s|@VERSION@|$version|g" "$branding/branding.desc"
sed -i "s|@BRANDING@|$branding|g" "$branding/stylesheet.qss"

sed -i "s|^branding:.*|branding: waveos|" "$settings/settings.conf"
for step in $OUR_PAGES; do
    # Where the step is shown and where what it decided is carried out.
    sed -i "s|^\( *- *\)$step *\$|\1${step}q|" "$settings/settings.conf"
    for place in "$settings/modules" /usr/share/calamares/modules; do
        if [ -f "$place/$step.conf" ]; then
            cp "$place/$step.conf" "$settings/modules/${step}q.conf"
            break
        fi
    done
    # Its page is looked for among the branding's files first.
    grep -qs "^qmlSearch:" "$settings/modules/${step}q.conf" || echo "qmlSearch: both" >> "$settings/modules/${step}q.conf"
done
for step in $DROPPED_STEPS; do
    sed -i "/^ *- *$step *\$/d" "$settings/settings.conf"
done

# Restarting at the end without the word of it to every console ("The system will reboot
# now!"), which showed on the screen for a moment.
sed -i '/^restartNowCommand:/d' "$settings/modules/finishedq.conf"
echo 'restartNowCommand: "systemctl --no-wall -i reboot"' >> "$settings/modules/finishedq.conf"

# The name the settings package gives the disk's part, where it is Kubuntu's. The folder the
# computer's firmware starts it from stays "ubuntu": the signed loader, which Secure Boot
# needs, looks for its settings nowhere else.
for conf in "$settings"/modules/*.conf; do
    sed -i 's/kubuntu_[0-9]*/WaveOS/g' "$conf"
done

# Its window above the dock, whose buttons along the bottom the dock lay over.
install -Dm644 "$here/kwinrulesrc" /etc/xdg/kwinrulesrc
# The screen left unlocked while WaveOS runs from the disc: it locked itself in the middle
# of an install, on an account that has no password.
install -Dm644 "$here/waveos-live.desktop" /etc/xdg/autostart/waveos-live.desktop
install -Dm755 "$here/waveos-start-installer" /usr/libexec/waveos-start-installer

# What starts it is called by WaveOS's name, in every language, and wears WaveOS's mark. Its
# package's entry is put aside, and WaveOS's is one of its own, which is there only while the
# installer is (TryExec): the installer is taken off a computer once that is installed.
if [ -f "$entry" ] || [ -f "$entry.stock" ]; then
    [ -f "$entry.stock" ] || dpkg-divert --quiet --rename --divert "$entry.stock" --add "$entry"
    sed -e '/^Name\[/d' -e '/^GenericName\[/d' -e '/^Comment\[/d' \
        -e "s|^Name=.*|Name=Install WaveOS|" \
        -e "s|^GenericName=.*|GenericName=Install WaveOS|" \
        -e "s|^Comment=.*|Comment=Install WaveOS on this computer|" \
        -e "s|^Icon=.*|Icon=$branding/logo.png|" \
        -e "/^StartupWMClass=/d" -e "/^TryExec=/d" -e "s|^\[Desktop Entry\]|&\nStartupWMClass=calamares\nTryExec=calamares|" \
        "$entry.stock" > "$ours"
    rm -f "$entry"
fi

# And what the menu bar and the Dock call its window, which they know by the program's name.
install -d /usr/local/share/applications
cat > /usr/local/share/applications/calamares.desktop << ENTRY
[Desktop Entry]
Type=Application
Name=Install WaveOS
Exec=calamares
Icon=$branding/logo.png
StartupWMClass=calamares
NoDisplay=true
ENTRY
