#!/bin/sh
# Installs the Weather built by build.sh. Run as root.
#   install.sh /path/to/build/dir
# What it needs to run: qml6-module-qtpositioning (where the computer is, from GeoClue),
# qml6-module-qtquick-particles (the rain and snow), qml6-module-qt-labs-platform (its
# menus in the menu bar) and qml6-module-qtcore. KDE's weather is a Plasma widget, not an
# app, so there is nothing to hide.
set -eu
build=${1:?the directory build.sh built into}

if command -v apt-get > /dev/null; then
    missing=
    for package in qml6-module-qtpositioning qml6-module-qtquick-particles qml6-module-qt-labs-platform qml6-module-qtcore; do
        dpkg -s "$package" > /dev/null 2>&1 || missing="$missing $package"
    done
    if [ -n "$missing" ]; then
        # shellcheck disable=SC2086
        DEBIAN_FRONTEND=noninteractive apt-get install -y -o DPkg::Lock::Timeout=900 --no-remove $missing || true
    fi
fi

cmake --install "$build"

# GeoClue tells where the computer is only to the apps its configuration names (or that an
# agent allows; Plasma has none): Weather is one. Settings'
# Location Services switch still turns every source off for it too.
if [ -d /etc/geoclue ]; then
    install -d /etc/geoclue/conf.d
    cat > /etc/geoclue/conf.d/50-waveos-weather.conf <<'CONF'
[org.waveos.Weather]
allowed=true
system=false
users=
CONF
    systemctl try-restart geoclue.service 2> /dev/null || true
fi
update-desktop-database --quiet /usr/share/applications 2> /dev/null || true
