#!/bin/sh
# Leaves the system with one look and no way to pick another: the light and dark global
# themes stay, and are the only choice; every other theme of any kind is removed and the
# settings pages that would choose between them are hidden. Run as root.
set -eu
here=$(cd "$(dirname "$0")" && pwd)

# Themes nothing here uses, each a package of its own that nothing else needs.
# btrfs-progs too: WaveOS installs on ext4, and with it in the start-up image a UEFI
# install hung behind the splash picture (black screen) until boot messages were on.
# With it gone, quiet splash and Secure Boot both start cleanly.
unused="yaru-theme-icon yaru-theme-gtk yaru-theme-sound yaru-theme-gnome-shell
        dmz-cursor-theme xcursor-themes gnome-accessibility-themes budgie-sddm-theme
        kde-style-oxygen-qt6 btrfs-progs"
installed=""
for package in $unused; do
    if dpkg-query -W -f='${Status}' "$package" 2> /dev/null | grep -q "ok installed"; then
        installed="$installed $package"
    fi
done
# shellcheck disable=SC2086
[ -z "$installed" ] || DEBIAN_FRONTEND=noninteractive apt-get purge -y $installed

# The desktop's own greeting at an account's first login, which welcomes it to another
# system by name. WaveOS has its own (setup/).
if dpkg-query -W -f='${Status}' plasma-welcome 2> /dev/null | grep -q "ok installed"; then
    DEBIAN_FRONTEND=noninteractive apt-get purge -y plasma-welcome
fi

# Ubuntu's own apps that draw their title bar and its buttons themselves, in a toolkit
# nothing here can restyle, so they can never have the window buttons every other window
# has. The Store and Settings do what they did.
foreign="snap-store firmware-updater desktop-security-center prompting-client"
for app in $foreign; do
    if snap list "$app" > /dev/null 2>&1; then
        snap remove "$app"
    fi
done

# A second file manager. WaveOS has one, Files; this one goes, with what only it used.
# Two packages that hold nothing themselves exist to pull it in beside the desktop: what
# else they pulled in is first marked as wanted for itself, so that removing them, now or
# in a later clean-up, takes nothing of the desktop away.
second="dolphin dolphin-plugins"
holders="kde-plasma-desktop kde-baseapps"
if dpkg-query -W -f='${Status}' dolphin 2> /dev/null | grep -q "ok installed"; then
    # shellcheck disable=SC2086
    going=$(printf '%s' "$second $holders" | tr ' ' '|')
    # shellcheck disable=SC2086
    kept=$(apt-cache depends --installed $holders | awk '/Depends:|Recommends:/ {print $2}' | grep -v '^<' | sort -u | grep -vxE "$going" || true)
    # shellcheck disable=SC2086
    [ -z "$kept" ] || apt-mark manual $kept > /dev/null
    # shellcheck disable=SC2086
    DEBIAN_FRONTEND=noninteractive apt-get -o DPkg::Lock::Timeout=240 purge -y $second $holders
fi

# Themes that come inside packages which have to stay. dpkg is told not to unpack them
# again, so an update does not bring them back, and the copies already here are deleted.
install -Dm644 "$here/dpkg-exclude.cfg" /etc/dpkg/dpkg.cfg.d/waveos-fixed-look
sed -n 's/^path-exclude=//p' "$here/dpkg-exclude.cfg" | while read -r pattern; do
    # Each pattern is a directory followed by /*, or a single file.
    rm -rf "${pattern%/\*}"
done

# What stays fixed, and which settings pages are hidden. These are system-wide and marked
# so that neither an account's own settings nor a global theme can override them.
for file in kdeglobals kwinrc kcminputrc plasmarc; do
    install -Dm644 "$here/xdg/$file" "/etc/xdg/$file"
done

# The interface font (Inter, from the fonts-inter package) first for the generic
# families, for GTK apps and Firefox; Qt and KDE apps take it from kdeglobals.
install -Dm644 "$here/fonts/55-waveos-interface-font.conf" /etc/fonts/conf.d/55-waveos-interface-font.conf
fc-cache -f

# The colour schemes those themes set.
install -Dm644 -t /usr/share/color-schemes "$here"/../colors/*.colors

# The two global themes that are left become the WaveOS ones: named so, and applying either
# lays out the WaveOS panels where Breeze's own taskbar would have come back.
python3 "$here/global-themes.py" "$here/../../desktop/layout.js"

# What purging the Budgie login theme leaves behind: files added to it before the login
# screen was built into the greeter.
rm -rf /usr/share/sddm/themes/ubuntu-budgie-login
