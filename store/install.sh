#!/bin/sh
# Installs the Store built by build.sh. Run as root.
#   install.sh /path/to/build/dir
# It installs waveos-store and its launcher entry (org.waveos.Store.desktop, which
# also opens appstream:// and snap:// links), and hides the app it stands in for, KDE's
# Discover: it stays installed (its update notifier and its back ends are the system's),
# and can still be started by name. What it needs to run: PackageKit and AppStream (the
# catalogue and the package manager), snapd (snaps), qml6-module-qtquick-shapes (the ring
# while an app installs) and qml6-module-qt-labs-platform (its menus in the menu bar).
set -eu
build=${1:?the directory build.sh built into}

if command -v apt-get > /dev/null; then
    missing=
    for package in packagekit appstream libappstreamqt3 libpackagekitqt6-2 qml6-module-qtquick-shapes \
                   qml6-module-qt-labs-platform qml6-module-qtquick-effects; do
        dpkg -s "$package" > /dev/null 2>&1 || missing="$missing $package"
    done
    if [ -n "$missing" ]; then
        # shellcheck disable=SC2086
        DEBIAN_FRONTEND=noninteractive apt-get install -y -o DPkg::Lock::Timeout=900 --no-remove $missing || true
    fi
fi

# The release before this one installed the Store under another program name and with
# another launcher entry: what it left would still answer for appstream:// and snap:// links
# beside the ones installed here.
rm -f /usr/bin/waveos-appstore /usr/share/applications/org.waveos.AppStore.desktop

cmake --install "$build"

# Discover, out of Search and the Applications view, as Preview hides Okular and
# Gwenview: a copy of its entry with NoDisplay set, in a folder before Ubuntu's. The links
# it opened (appstream://, snap://) open the Store, as system/debloat/mimeapps.list says.
packaged=/usr/share/applications
overrides=/usr/local/share/applications
install -d "$overrides"
for entry in org.kde.discover.desktop org.kde.discover.snap.urlhandler.desktop org.kde.discover.urlhandler.desktop; do
    [ -f "$packaged/$entry" ] || continue
    awk '
        /^NoDisplay=/ && main { next }
        /^\[/ { if (main) { print "NoDisplay=true"; done = 1 } main = ($0 == "[Desktop Entry]") && !done }
        { print }
        END { if (main) print "NoDisplay=true" }
    ' "$packaged/$entry" > "$overrides/$entry"
done
update-desktop-database --quiet "$overrides" 2> /dev/null || true
update-desktop-database --quiet /usr/share/applications 2> /dev/null || true

