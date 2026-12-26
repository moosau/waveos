#!/bin/sh
# Gives an account that has never chosen a look the WaveOS light colours, in place of the
# desktop's own built-in ones. An account that has chosen one (in Setup or Settings →
# Appearance) keeps it. Run as the desktop user from inside the Plasma session.
set -eu

if [ -z "$(kreadconfig6 --file kdeglobals --group General --key ColorScheme)" ]; then
    plasma-apply-colorscheme WaveOSLight > /dev/null
fi
