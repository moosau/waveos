#!/bin/sh
# Builds KDE's KCoreAddons with one mend of KDE's own on top (unmap-once.patch, their commit
# 0a405e53 exactly, in their 6.32; Ubuntu 26.04 has 6.24). It gave a shared block of memory back
# twice as a program quit, and whatever another thread had been given there meanwhile went with
# it: Plasma crashed when it was stopped while it loaded a wallpaper.
#
# Once Ubuntu's version has the change, this builds that version as it is (build-patched.sh says
# so): time to take this folder out, and give machines Ubuntu's package back (scripts/README.md).
# Run in the VM as the desktop user; see scripts/build-patched.sh.
set -eu
here=$(cd "$(dirname "$0")" && pwd)

sh "$here/../../../scripts/build-patched.sh" kf6-kcoreaddons kcoreaddons "A shared cache is unmapped once, as KDE mended it." "$here/unmap-once.patch"
