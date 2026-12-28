#!/bin/sh
# Builds WaveOS.Design, the design system's QML module, and its gallery. Run in the VM as the
# desktop user. Needs cmake, the Qt 6 base and declarative development packages and
# KDE's KConfig and KWindowSystem (the glass's blur).
#
# The tokens are not made here: Tokens.qml and the files beside it are generated from
# the design kit by tokens/build.py and kept in the repository (README.md says how).
. "$(dirname "$0")/../../tools/build/component.sh"
