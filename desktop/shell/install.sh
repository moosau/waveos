#!/bin/sh
# Installs the shell built by build.sh, and has every session start it. Run as root.
#   install.sh /path/to/build/dir
set -eu
build=${1:?the directory build.sh built into}

cmake --install "$build"
# Started with the session through the keeper, which starts it again if it ever stops. (The
# entry the window manager knows the shell by stays the one in applications/.)
install -d /etc/xdg/autostart
rm -f /etc/xdg/autostart/waveos-shell.desktop
install -m 644 "$(dirname "$0")/../../core/session/plasma/waveos-shell-autostart.desktop" /etc/xdg/autostart/waveos-shell.desktop
install -Dm644 "$(dirname "$0")/../../core/session/plasma/waveos-shell.service" /usr/lib/systemd/user/waveos-shell.service
install -d /usr/lib/systemd/user/plasma-core.target.wants
ln -sf ../waveos-shell.service /usr/lib/systemd/user/plasma-core.target.wants/waveos-shell.service

# The shell is the notification server. Ubuntu's AppArmor profile for notify-send lets it
# send a notification but not ask what the server can do, nor hear back, so its actions
# (-A) never worked with any server; these lines, which the profile reads from local/,
# let it.
if [ -f /etc/apparmor.d/notify-send ]; then
    install -d /etc/apparmor.d/local
    cat > /etc/apparmor.d/local/notify-send <<'RULES'
# Written by WaveOS (shell/install.sh): notify-send's actions.
dbus (send) bus=session path=/org/freedesktop/Notifications interface=org.freedesktop.Notifications member={GetCapabilities,CloseNotification},
dbus (receive) bus=session path=/org/freedesktop/Notifications interface=org.freedesktop.Notifications member={ActionInvoked,NotificationClosed,ActivationToken},
RULES
    if command -v apparmor_parser > /dev/null 2>&1 && [ -d /sys/kernel/security/apparmor ]; then
        apparmor_parser -r /etc/apparmor.d/notify-send || true
    fi
fi
