#!/bin/sh
# Compatibility entry point for existing release clients and build commands.
exec sh "$(dirname "$0")/../distribution/iso/build.sh" "$@"
