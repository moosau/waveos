#!/bin/sh
# Rebuilds both programs that carry the login interface, after a change to interface/,
# status/, or either patch. Run in the VM as the desktop user. Takes several minutes.
set -eu
here=$(cd "$(dirname "$0")" && pwd)

sh "$here/sddm/build.sh"
sh "$here/kscreenlocker/build.sh"
