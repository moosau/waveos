#!/bin/sh
# Runs every test of the repo's that is a file of QML: <folder>/tests/tst_<name>.qml. Each
# checks what a program works out, with no window: it says OK or FAILED and exits 0 or 1.
# Needs Qt, so it runs in the VM, from a checkout (scripts/release.sh does it for every
# release); it may run beside anything.
#
#   sh scripts/tests.sh
set -u
repo=$(cd "$(dirname "$0")/.." && pwd)
qml=$(command -v qml6 || ls /usr/lib/qt6/bin/qml 2> /dev/null) || {
    echo "no program to run QML with: install qml-qt6" >&2
    exit 2
}
export QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 QT_LOGGING_RULES='*.debug=true;qt.*.debug=false'
ran=0
failed=0
for test in "$repo"/*/tests/tst_*.qml "$repo"/*/*/tests/tst_*.qml; do
    [ -f "$test" ] || continue
    ran=$((ran + 1))
    name=${test#"$repo"/}
    said=$(timeout 60 "$qml" "$test" 2>&1)
    status=$?
    # A file that did not load can end without saying so: it has to say OK as well.
    if [ "$status" -eq 0 ] && printf '%s\n' "$said" | grep -q 'OK [0-9]* passed'; then
        echo "$name: $(printf '%s\n' "$said" | sed -n 's/.*\(OK [0-9]* passed.*\)/\1/p' | tail -n 1)"
    else
        failed=$((failed + 1))
        printf '%s failed (status %s):\n%s\n' "$name" "$status" "$said"
    fi
done
[ "$ran" -gt 0 ] || { echo "no tests found under $repo" >&2; exit 2; }
[ "$failed" -eq 0 ]
