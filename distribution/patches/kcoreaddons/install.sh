#!/bin/sh
# Installs what build.sh built. Run as root; see scripts/install-patched.sh.
#   install.sh /path/to/dir/with/debs
set -eu
here=$(cd "$(dirname "$0")" && pwd)

sh "$here/../../../scripts/install-patched.sh" "${1:?directory holding the built .deb files}"
