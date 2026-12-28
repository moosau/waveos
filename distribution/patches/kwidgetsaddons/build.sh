#!/bin/sh
# Builds this repo's KWidgetsAddons, the library KDE apps show their alerts with: an alert laid out the way
# WaveOS lays one out, the app's icon at the top left and the words left-aligned under it (alerts.patch).
# Run in the VM as the desktop user; see scripts/build-patched.sh.
set -eu
here=$(cd "$(dirname "$0")" && pwd)

sh "$here/../../../scripts/build-patched.sh" kf6-kwidgetsaddons kwidgetsaddons "Alerts laid out as WaveOS lays them out." "$here/alerts.patch"
