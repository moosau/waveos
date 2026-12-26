#!/bin/sh
# Makes the WaveOS decoration the frame of every window in the running session. Run as the
# desktop user, from inside the session or with its bus address set.
set -eu

# KWin still keeps its decoration settings under the name of the previous API.
group=org.kde.kdecoration2

# Where system/fixed-look is installed the frame is already fixed system-wide, and the
# setting cannot be written from an account.
if [ "$(kreadconfig6 --file kwinrc --group "$group" --key library)" != org.waveos.decoration ]; then
    kwriteconfig6 --file kwinrc --group "$group" --key library org.waveos.decoration
    kwriteconfig6 --file kwinrc --group "$group" --key theme WaveOS
fi
qdbus6 org.kde.KWin /KWin org.kde.KWin.reconfigure

# The terminal opens with the WaveOS profile (installed by install.sh) unless this account
# has already picked one of its own.
if [ -z "$(kreadconfig6 --file konsolerc --group "Desktop Entry" --key DefaultProfile)" ]; then
    kwriteconfig6 --file konsolerc --group "Desktop Entry" --key DefaultProfile WaveOSLight.profile
fi
