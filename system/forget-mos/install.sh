#!/bin/sh
# WaveOS was called MOS until 0.0.7. On a machine that had MOS, takes away what MOS put
# in place under its old names, now that the same things are installed under WaveOS's,
# and moves each account's own settings and files across. Run as root, by install.sh,
# first in its system stage; on a machine that never had MOS it finds nothing to do.
#
# An update from MOS runs inside MOS's own updater (/usr/libexec/mos-update, in
# mos-update.service), which goes on writing /var/lib/mos while this runs and reads the
# token in /etc/mos; and programs of the session still running read /usr/share/mos and
# ~/.config/mos until the next login. So those are kept, or left as links to WaveOS's
# folders, and waveos-forget-mos takes them away once that updater has finished (the
# update check runs it, at start-up and daily).
set -eu
here=$(cd "$(dirname "$0")" && pwd)

qml=$(qtpaths6 --query QT_INSTALL_QML 2> /dev/null || echo /usr/lib/x86_64-linux-gnu/qt6/qml)
plugins=$(qtpaths6 --query QT_INSTALL_PLUGINS 2> /dev/null || echo /usr/lib/x86_64-linux-gnu/qt6/plugins)

# The last part, for later: the update check runs it.
install -Dm755 "$here/waveos-forget-mos" /usr/libexec/waveos-forget-mos

[ -e /usr/share/mos ] || [ -e /usr/bin/mos-shell ] || [ -d /etc/mos ] || [ -d /var/lib/mos ] || exit 0
echo "Taking away MOS's old names"

# --- What keeps the machine up to date. The token is the machine's own and cannot be
# made again: copied, never moved, until the old updater is done with it.
install -d -m755 /etc/waveos /var/lib/waveos
if [ -f /etc/mos/update-token ] && [ ! -f /etc/waveos/update-token ]; then
    install -m600 /etc/mos/update-token /etc/waveos/update-token
fi
for found in update.json update-put-off; do
    if [ -f "/var/lib/mos/$found" ] && [ ! -f "/var/lib/waveos/$found" ]; then
        cp -p "/var/lib/mos/$found" /var/lib/waveos/
    fi
done
systemctl disable --now mos-update-check.timer 2> /dev/null || true
systemctl disable --now mos-update-scheduled.timer 2> /dev/null || true
rm -f /usr/libexec/mos-update-check /usr/libexec/mos-update-schedule \
    /usr/lib/systemd/system/mos-update-check.service /usr/lib/systemd/system/mos-update-check.timer \
    /usr/lib/systemd/system/mos-update-schedule@.service /etc/systemd/system/mos-update-scheduled.timer \
    /etc/polkit-1/rules.d/50-mos-update.rules

# --- Services and the programs they start.
systemctl disable --now mos-app-icons.path 2> /dev/null || true
systemctl --global disable mos-publish-wallpaper.path 2> /dev/null || true
rm -f /usr/lib/systemd/system/mos-app-icons.service /usr/lib/systemd/system/mos-app-icons.path \
    /etc/systemd/system/multi-user.target.wants/mos-app-icons.path \
    /usr/lib/systemd/user/mos-publish-wallpaper.service /usr/lib/systemd/user/mos-publish-wallpaper.path \
    /etc/systemd/user/graphical-session.target.wants/mos-publish-wallpaper.path \
    /usr/lib/systemd/user/graphical-session.target.wants/mos-publish-wallpaper.service \
    /usr/libexec/mos-app-icons /usr/libexec/mos-account-setup /usr/libexec/mos-publish-wallpaper \
    /usr/libexec/mos-set-face /usr/libexec/mos-screens-session /usr/libexec/mos-screens-launch \
    /usr/libexec/mos-screens-systemd /usr/libexec/mos-screens-input /usr/libexec/mos-screens-rebuild-seat
systemctl daemon-reload

# --- MOS's programs, their launcher entries, and what starts them with a session.
for program in mos-shell mos-settings mos-setup mos-finder mos-textedit mos-calculator \
               mos-design-gallery mos-terminal-look mos-screens; do
    rm -f "/usr/bin/$program"
done
rm -f /usr/share/applications/mos-shell.desktop /usr/share/applications/mos-settings.desktop \
    /usr/share/applications/mos-setup.desktop /usr/share/applications/mos-screens-input.desktop \
    /usr/share/applications/org.mos.Finder.desktop /usr/share/applications/org.mos.TextEdit.desktop \
    /usr/share/applications/org.mos.Calculator.desktop \
    /usr/share/dbus-1/services/org.mos.Finder.FileManager1.service \
    /etc/xdg/autostart/mos-shell.desktop /etc/xdg/autostart/mos-screens-watch.desktop \
    /etc/xdg/autostart/mos-account-setup.desktop /etc/xdg/autostart/mos-setup.desktop \
    /etc/xdg/autostart/mos-live.desktop
rm -rf "$qml/Mos" /usr/include/mos

# --- The window frame, the window-opening effect, the desktop's scripts, the second
# desktop's plugin: two of each would both be loaded, and both take the same keys.
rm -f "$plugins/org.kde.kdecoration3/org.mos.decoration.so" "$plugins/kwin/plugins/mos-screens-seat.so"
rm -rf /usr/share/kwin/effects/mos_windowopen /usr/share/kwin/scripts/mos-dock-reveal \
    /usr/share/kwin/scripts/mos-spotlight-key /usr/share/kwin/scripts/mos-screenshot-key
rm -f /usr/share/konsole/MOSDark.profile /usr/share/konsole/MOSLight.profile \
    /usr/share/konsole/MOSDark.colorscheme /usr/share/konsole/MOSLight.colorscheme /usr/share/konsole/MOS.bashrc
rm -f /etc/apt/apt.conf.d/80mos-screens-seat

# --- The login screen.
rm -f /etc/sddm.conf.d/90-mos.conf /usr/share/polkit-1/actions/org.mos.set-face.policy \
    /etc/polkit-1/rules.d/50-mos-face.rules /usr/lib/tmpfiles.d/mos-login.conf
rm -rf /var/lib/mos-login
if [ -f /etc/sddm/login.conf ]; then
    sed -i 's/MOS Password Dots/WaveOS Password Dots/g' /etc/sddm/login.conf
fi

# --- Looks: colour schemes, icon themes, the dock's skins, the password dot. The old
# dot's font settings go with its font, or each font's settings would take the dot from
# the other's and there would be none.
rm -f /usr/share/color-schemes/MOSDark.colors /usr/share/color-schemes/MOSLight.colors
rm -rf /usr/share/fonts/truetype/mos /usr/share/icons/MOS /usr/share/icons/MOS-dark /usr/share/icons/MOS-places \
    "/usr/share/plasma/plasmoids/PearDock/contents/skins/MOS" "/usr/share/plasma/plasmoids/PearDock/contents/skins/MOS Light"
rm -f /etc/fonts/conf.d/75-mos-password-dots.conf
for splash in /usr/share/plasma/look-and-feel/org.kde.breeze.desktop /usr/share/plasma/look-and-feel/org.kde.breezedark.desktop; do
    rm -f "$splash/contents/splash/images/mos.png"
done
# The launcher entries MOS's icon tool made: left, the new tool would take them for the
# apps' own.
if [ -d /usr/local/share/applications ]; then
    grep -l '^X-MOS-Icon-Entry=' /usr/local/share/applications/*.desktop 2> /dev/null | while read -r entry; do
        rm -f "$entry"
    done
fi
rm -f /etc/dpkg/dpkg.cfg.d/mos-fixed-look

# --- The start-up picture: the alternative goes before the theme it names. The boot
# splash stage, later in this stage, makes the initramfs and the boot menu again.
update-alternatives --remove default.plymouth /usr/share/plymouth/themes/mos/mos.plymouth 2> /dev/null || true
rm -rf /usr/share/plymouth/themes/mos
rm -f /etc/default/grub.d/50-mos-splash.cfg

# --- What programs of the running session still read from /usr/share/mos (the dock's
# icons, the wallpaper): a link to WaveOS's until the next start.
if [ -d /usr/share/mos ] && [ ! -L /usr/share/mos ]; then
    rm -rf /usr/share/mos
    ln -s waveos /usr/share/mos
fi

# --- Each account: its own settings and files under WaveOS's names, and its desktop's
# settings that named MOS's looks. Done as the account itself, never as root: the files
# are the account's own, and a link in its home can reach only what the account can.
getent passwd | while IFS=: read -r user _ uid _ _ home _; do
    [ "$uid" -ge 1000 ] && [ "$uid" -lt 60000 ] && [ -d "$home" ] || continue
    runuser -u "$user" -- sh -s "$home" < "$here/account.sh" || echo "could not move $user's settings across" >&2
done
