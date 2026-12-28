#!/bin/sh
# Builds this repo's System Settings: its sidebar drawn and behaving as WaveOS's sidebar (sidebar.patch).
# Run in the VM as the desktop user; see scripts/build-patched.sh.
set -eu
here=$(cd "$(dirname "$0")" && pwd)

sh "$here/../../../scripts/build-patched.sh" systemsettings systemsettings "Sidebar drawn as WaveOS draws one." "$here/sidebar.patch"
