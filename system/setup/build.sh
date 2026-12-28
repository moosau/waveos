#!/bin/sh
# Builds WaveOS's Setup, what an account sees at its first login. Run in the VM as the
# desktop user. Needs cmake and the Qt 6 base and declarative development packages.
. "$(dirname "$0")/../../tools/build/component.sh"
