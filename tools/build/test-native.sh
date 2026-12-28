#!/bin/sh
# Test against a private bus and temporary data. No desktop session is required.
set -eu
repo=$(cd "$(dirname "$0")/../.." && pwd)
build=$(mktemp -d)
trap 'rm -rf "$build"' EXIT
cmake -S "$repo/tests/unit" -B "$build"
cmake --build "$build" --parallel 2
ctest --test-dir "$build" --output-on-failure
