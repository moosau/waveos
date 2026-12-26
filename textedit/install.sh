#!/bin/sh
# Installs the TextEdit built by build.sh. Run as root.
#   install.sh /path/to/build/dir
# It installs waveos-textedit and its launcher entry (org.waveos.TextEdit.desktop, which opens
# rich and plain text: RTF, HTML, Markdown, logs and source code). What it needs to run:
# qml6-module-qtquick-dialogs (the open and save dialogs, the colour picker),
# qml6-module-qt-labs-platform (its menus in the menu bar), qml6-module-qtcore, and fonts
# with the same measurements, so documents break their lines in the same places and set
# them as tall: fonts-liberation (Liberation Serif, Sans and Mono stand in for Times,
# Helvetica and Courier; main.cpp). Spelling is checked with Enchant
# (libenchant-2-2) and the dictionaries it finds (hunspell-en-us, aspell-en), which Ubuntu's
# desktop has; without them nothing is marked. Printing is Qt's (libqt6printsupport6), to
# the printers CUPS has, or to a PDF file.
set -eu
build=${1:?the directory build.sh built into}

if command -v apt-get > /dev/null; then
    missing=
    for package in qml6-module-qtquick-dialogs qml6-module-qt-labs-platform qml6-module-qtcore \
                   fonts-liberation; do
        dpkg -s "$package" > /dev/null 2>&1 || missing="$missing $package"
    done
    if [ -n "$missing" ]; then
        # shellcheck disable=SC2086
        DEBIAN_FRONTEND=noninteractive apt-get install -y -o DPkg::Lock::Timeout=900 --no-remove $missing || true
    fi
fi

cmake --install "$build"
update-desktop-database --quiet /usr/share/applications 2> /dev/null || true
