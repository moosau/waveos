#!/bin/sh
# Takes the tools that come with Ubuntu and KDE but are not apps anyone opens out of
# Search and the Applications view: they stay installed, for what needs them, and can
# still be started by name. Run as root.
#
# Each is hidden by a copy of its own entry with NoDisplay set, in a folder that comes
# before the packaged ones, so nothing of Ubuntu's is changed; the copy keeps the entry's
# command, so a file that asks for the tool still opens in it.
set -eu

packaged=/usr/share/applications
overrides=/usr/local/share/applications

# The entries, by what each is:
HIDDEN="
htop.desktop
vim.desktop
info.desktop
net.nokyan.Resources.desktop
org.kde.drkonqi.coredump.gui.desktop
org.kde.kmenuedit.desktop
kde_wacom_tabletfinder.desktop
im-config.desktop
org.freedesktop.IBus.Setup.desktop
gnome-language-selector.desktop
org.kubuntu.manage-software.desktop
org.kubuntu.driver-manager.desktop
software-properties-lxqt.desktop
software-properties-drivers-lxqt.desktop
update-manager.desktop
org.kde.bluedevilsendfile.desktop
org.kde.bluedevilwizard.desktop
org.kde.plasma.emojier.desktop
org.kde.kcharselect.desktop
org.kde.discover.desktop
org.kde.spectacle.desktop
"
# In order: terminal programs (Htop, Vim, TeXInfo) and a second System Monitor (Resources);
# KDE's crash viewer, menu editor and tablet files; the input-method and language tools
# (Settings' Language & Region does this); Kubuntu's software, driver and update tools
# (WaveOS updates itself, and Store installs); Bluetooth's sending and pairing windows
# (Settings' Bluetooth pairs, the Bluetooth menu sends); the emoji picker, which its key
# opens, and KDE's character table (from the emoji picker); and KDE's Discover, whose
# place WaveOS's own Store (store/) has taken; and KDE's Spectacle, whose screenshots
# and recordings are the shell's own (the screenshot toolbar and its keys).

# Of those, the ones whose own global keys are taken away too: Spectacle's entry asks for
# Print and a handful of Meta keys, which then reached Spectacle instead of WaveOS's own.
KEYLESS="org.kde.spectacle.desktop"

# The disc's own "Install WaveOS", which stayed on computers installed from a disc up to 0.9.87
# though the installer itself was gone. This one file, and only while it is WaveOS's.
left="$packaged/kubuntu-calamares.desktop"
if [ -f "$left" ] && grep -qx 'Name=Install WaveOS' "$left" && ! command -v calamares > /dev/null; then
    rm -f "$left"
fi

install -d "$overrides"
for entry in $HIDDEN; do
    [ -f "$packaged/$entry" ] || continue
    # The entry as it is, with NoDisplay set in its first group and nowhere else: its
    # actions keep theirs.
    keyless=0
    case " $KEYLESS " in *" $entry "*) keyless=1 ;; esac
    awk -v keyless="$keyless" '
        /^NoDisplay=/ && main { next }
        /^X-KDE-Shortcuts=/ && keyless { next }
        /^\[/ { if (main) { print "NoDisplay=true"; done = 1 } main = ($0 == "[Desktop Entry]") && !done }
        { print }
        END { if (main) print "NoDisplay=true" }
    ' "$packaged/$entry" > "$overrides/$entry"
done
update-desktop-database --quiet "$overrides" 2> /dev/null || true

# KDE's word that there are updates, a sign of its own in the menu bar: the Store says so
# (its badge in the system's menu), and Settings' Software Update. It is put aside, not
# taken out, so that an update of its package does not bring it back.
notifier=/etc/xdg/autostart/org.kde.discover.notifier.desktop
if [ -e "$notifier" ]; then
    dpkg-divert --quiet --rename --divert "$notifier.stock" --add "$notifier"
fi
