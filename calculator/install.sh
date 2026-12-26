#!/bin/sh
# Installs the Calculator built by build.sh, and takes the other calculators out of the
# launcher: WaveOS has one Calculator. Run as root.
#   install.sh /path/to/build/dir
set -eu
build=${1:?the directory build.sh built into}

# Entries here come before the packaged ones of the same name, so nothing of Ubuntu's is
# overwritten.
overrides=/usr/local/share/applications
# The launcher entries of the other calculators that may be installed: KDE's and GNOME's.
# Whatever asks for one of these (a keyboard's calculator key, a file that says which app
# it wants) gets WaveOS's Calculator.
REPLACED="org.kde.kcalc org.gnome.Calculator"

cmake --install "$build"

install -d "$overrides"
for entry in $REPLACED; do
    cat > "$overrides/$entry.desktop" <<HIDDEN
[Desktop Entry]
Type=Application
Name=Calculator
Exec=waveos-calculator
Icon=accessories-calculator
NoDisplay=true
HIDDEN
done
update-desktop-database --quiet "$overrides" 2> /dev/null || true
