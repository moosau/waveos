#!/bin/sh
# Installs the Settings app built by build.sh, and takes the other settings programs out
# of the launcher: WaveOS has one Settings. Run as root.
#   install.sh /path/to/build/dir
set -eu
build=${1:?the directory build.sh built into}
here=$(cd "$(dirname "$0")" && pwd)

# Entries here come before the packaged ones of the same name, so nothing of Ubuntu's is
# overwritten.
overrides=/usr/local/share/applications
# The launcher entries of the other settings programs that are installed: KDE's and
# GNOME's. Whatever asks for one of these gets WaveOS's Settings.
REPLACED="systemsettings kdesystemsettings org.gnome.Settings"

cmake --install "$build"

# Privacy & Security's switch for Location Services, which needs an administrator.
install -Dm755 "$here/privacy/waveos-location" /usr/libexec/waveos-location
install -Dm644 "$here/privacy/org.waveos.location.policy" /usr/share/polkit-1/actions/org.waveos.location.policy
# Startup Disk: what the computer can start up from, seen by anyone, changed by an
# administrator.
install -Dm755 "$here/startup/waveos-startup-disks" /usr/libexec/waveos-startup-disks
install -Dm755 "$here/startup/waveos-startup-disk" /usr/libexec/waveos-startup-disk
install -Dm644 "$here/startup/org.waveos.startup-disk.policy" /usr/share/polkit-1/actions/org.waveos.startup-disk.policy
# Lock Screen's switches for what the login screen shows, and Users & Groups' automatic
# login.
install -Dm755 "$here/lockscreen/waveos-login-option" /usr/libexec/waveos-login-option
# The helper's name before it did more than the power buttons.
rm -f /usr/libexec/waveos-login-power
install -Dm755 "$here/lockscreen/waveos-autologin" /usr/libexec/waveos-autologin
install -Dm644 "$here/lockscreen/org.waveos.login.policy" /usr/share/polkit-1/actions/org.waveos.login.policy

install -d "$overrides"
for entry in $REPLACED; do
    cat > "$overrides/$entry.desktop" <<HIDDEN
[Desktop Entry]
Type=Application
Name=Settings
Exec=waveos-settings
Icon=waveos-settings
NoDisplay=true
HIDDEN
done
