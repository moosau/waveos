#!/bin/sh
# Installs the Preview built by build.sh. Run as root.
#   install.sh /path/to/build/dir
# It installs waveos-preview and its launcher entry (org.waveos.Preview.desktop, which opens
# PDFs and pictures), and hides the two apps it stands in for, KDE's Okular and Gwenview:
# they stay installed, and a file that asks for one by name still opens in it. What it needs
# to run: qml6-module-qtquick-pdf (the PDF pages), qml6-module-qtquick-dialogs (the open
# dialog), qml6-module-qt-labs-platform (its menus in the menu bar), qml6-module-qtcore,
# and qt6-image-formats-plugins (WebP, TIFF and HEIF pictures). Saving markup into a PDF
# uses libqpdf30, which the printing filters already bring; without it markup is shown but
# not saved.
set -eu
build=${1:?the directory build.sh built into}

if command -v apt-get > /dev/null; then
    missing=
    for package in qml6-module-qtquick-pdf qml6-module-qtquick-dialogs qml6-module-qt-labs-platform \
                   qml6-module-qtcore qt6-image-formats-plugins; do
        dpkg -s "$package" > /dev/null 2>&1 || missing="$missing $package"
    done
    if [ -n "$missing" ]; then
        # shellcheck disable=SC2086
        DEBIAN_FRONTEND=noninteractive apt-get install -y -o DPkg::Lock::Timeout=900 --no-remove $missing || true
    fi
fi

cmake --install "$build"

# Okular and Gwenview, out of Search and the Applications view, as system/hidden-apps
# hides the rest: a copy of each entry with NoDisplay set, in a folder before Ubuntu's.
packaged=/usr/share/applications
overrides=/usr/local/share/applications
install -d "$overrides"
for entry in org.kde.okular.desktop org.kde.gwenview.desktop; do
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
