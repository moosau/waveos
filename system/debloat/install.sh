#!/bin/sh
# Takes away what an install of WaveOS on Ubuntu brings that WaveOS does not use: Ubuntu's own
# desktop (GNOME, its login screen and settings, and its second copy of every app), KDE's
# games and extras, and the collecting of crash reports. One app of each kind stays: the
# ones the Dock and Default Apps offer. Run as root.
#
# Before anything is removed, what apt would remove is checked against what WaveOS needs;
# if any of that would go, nothing is removed.
set -eu
here=$(cd "$(dirname "$0")" && pwd)

# Ubuntu's desktop, its Files (Nautilus) with it: WaveOS has its own Files.
GNOME="gnome-shell gdm3 nautilus nautilus-extension-gnome-terminal gnome-control-center gnome-initial-setup ptyxis gnome-text-editor
       gnome-calculator loupe papers gnome-clocks gnome-characters gnome-logs
       gnome-disk-utility baobab seahorse yelp sysprof gnome-font-viewer"
# KDE's games, its chat and phone apps, and its tools for what Settings already does.
KDE="kfind kmahjongg kmines kpat ksudoku neochat qrca kdeconnect khelpcenter ksystemlog
     kinfocenter kwalletmanager usb-creator-kde synaptic plasma-welcome"
# Crash reports for the makers of the system under WaveOS (system/crash-reports switches
# them off), and the crash kernel, which holds back up to 512 MB of memory at every start.
REPORTS="apport apport-kde apport-gtk whoopsie kdump-tools"

# What must never be removed with them. A name matching this in apt's plan stops it, unless
# apt would only autoremove it as unused (below): then it is kept and the rest still goes.
# Each is a whole package name, or the whole family of one kind that is WaveOS's own: so
# `cups` keeps CUPS's own packages but not `cups-pk-helper`, which only GNOME's Settings
# uses, and `plasma-desktop` does not keep `plasma-welcome`.
# Of the kernels, the one running and Ubuntu's kernel package; older kernels left behind
# by updates may go, as Ubuntu's own clean-up removes them.
running=$(uname -r)
KEEP="waveos-.*|plasma-workspace.*|plasma-desktop.*|kwin.*|sddm.*|konsole.*|okular.*|gwenview.*|ark|spectacle|firefox"
KEEP="$KEEP|xdg-desktop-portal-kde.*|xdg-desktop-portal|polkit-kde.*|powerdevil.*|kscreen.*|bluedevil.*|plasma-nm.*|plasma-pa.*|network-manager.*"
KEEP="$KEEP|pipewire.*|wireplumber.*|cups|cups-(client|common|core-drivers|daemon|filters-core-drivers|filters|ipp-utils|ppdc|server-common|browsed|bsd)"
KEEP="$KEEP|bluez.*|plymouth.*|grub2?(-.*)?|linux-(generic|image-generic|headers-generic).*|linux-(image|modules)(-extra)?(-unsigned)?-$running"
KEEP="$KEEP|libkf6.*|libqt6.*|qt6-.*|kio(-.*)?|calamares.*"
# WaveOS's own programs use these even though their names are of the desktop they came
# with: the Secret Service (Passwords and the login keyring), Evolution Data Server
# (shared calendars and address books installed by other packages), AccountsService (Settings and the login screen),
# gsettings (GTK apps and Settings' sounds), and the printer and scanner tools Settings
# runs.
KEEP="$KEEP|gnome-keyring(-.*)?|libpam-gnome-keyring|libsecret-.*"
KEEP="$KEEP|evolution-data-server.*|libedataserver.*|libecal.*|libebook.*|libedata.*|libebackend.*|libical-glib.*"
KEEP="$KEEP|accountsservice|xwayland|pkexec|polkitd|libglib2.0-bin|gsettings-desktop-schemas|dconf-gsettings-backend|dconf-service"
KEEP="$KEEP|sane-utils|libsane1.*|upower|udisks2"
NEEDED="^($KEEP)$"

. "$here/../../scripts/wait-dpkg.sh"
wait_dpkg

installed=""
# shellcheck disable=SC2086
for package in $GNOME $KDE $REPORTS; do
    if dpkg-query -W -f='${Status}' "$package" 2> /dev/null | grep -q "ok installed"; then
        installed="$installed $package"
    fi
done

if [ -n "$installed" ]; then
    # shellcheck disable=SC2086
    purge_plan() {
        apt-get -s purge --autoremove $installed | awk '/^(Purg|Remv) / {print $2}'
    }
    plan=$(purge_plan)
    blocked=$(printf '%s\n' "$plan" | grep -E "$NEEDED" || true)
    if [ -n "$blocked" ]; then
        # What apt would only autoremove because GNOME used to need it (the Secret Service,
        # Evolution Data Server, AccountsService and the like) is wanted for itself: made
        # manual so that it stays while the rest goes. What would still be removed with them
        # is what removing the rest breaks; then nothing is removed.
        # shellcheck disable=SC2086
        apt-mark manual $blocked > /dev/null 2>&1 || true
        plan=$(purge_plan)
        blocked=$(printf '%s\n' "$plan" | grep -E "$NEEDED" || true)
    fi
    if [ -n "$blocked" ]; then
        # Left for another time rather than stopping the install or update it is part of.
        echo "debloat: removing these would also remove what WaveOS needs; nothing was removed:" >&2
        printf '  %s\n' $blocked >&2
    else
        echo "debloat: removing $(printf '%s\n' "$plan" | wc -l) packages"
        # shellcheck disable=SC2086
        DEBIAN_FRONTEND=noninteractive apt-get -o DPkg::Lock::Timeout=600 purge -y --autoremove $installed
    fi
fi

# What of Ubuntu's own desktop is still here, because removing it was held back or left
# some behind: said plainly, not removed here.
left=""
for package in gnome-shell gnome-shell-common gnome-session ubuntu-session ubuntu-desktop ubuntu-desktop-minimal gdm3 gnome-control-center nautilus; do
    if dpkg-query -W -f='${Status}' "$package" 2> /dev/null | grep -q "ok installed"; then
        left="$left $package"
    fi
done
if [ -n "$left" ]; then
    echo "debloat: Ubuntu's own desktop is still installed:$left" >&2
fi

# Folders open in Files. Another app that says it opens folders (Disk Usage Analyzer
# did) is not chosen for them by accident.
sh "$here/retire.sh"
install -Dm644 "$here/waveos-video.desktop" /usr/local/share/applications/waveos-video.desktop
install -Dm644 "$here/waveos-plain-text.desktop" /usr/local/share/applications/waveos-plain-text.desktop
update-desktop-database --quiet /usr/local/share/applications
install -Dm644 "$here/mimeapps.list" /etc/xdg/mimeapps.list

# The crash kernel's share of memory went with kdump-tools; the boot menu is written
# again without it.
if command -v update-grub > /dev/null; then
    update-grub 2> /dev/null
fi
