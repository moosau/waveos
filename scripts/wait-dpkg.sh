#!/bin/sh
# Waits until nothing else is installing packages. Ubuntu's own daily update and
# PackageKit take dpkg's lock on their own schedule, often just after start-up, and
# `dpkg -i` gives up at once when it is taken. Sourced by the scripts that install.
#   . "$repo/scripts/wait-dpkg.sh"; wait_dpkg
wait_dpkg() {
    waited=0
    while fuser /var/lib/dpkg/lock-frontend /var/lib/dpkg/lock > /dev/null 2>&1; do
        [ "$waited" -eq 0 ] && echo "waiting for another package install to finish..." >&2
        waited=$((waited + 3))
        if [ "$waited" -ge 900 ]; then
            echo "dpkg is still locked after 15 minutes; giving up" >&2
            return 1
        fi
        sleep 3
    done
}

# dpkg -i with the given arguments, once nothing else is installing; tried again while
# something else takes the lock in the moment between the wait and the install.
dpkg_install() {
    tries=0
    while :; do
        wait_dpkg || return 1
        errors=$(mktemp)
        if dpkg -i "$@" 2> "$errors"; then
            cat "$errors" >&2
            rm -f "$errors"
            return 0
        fi
        if grep -q 'lock' "$errors" && [ "$tries" -lt 60 ]; then
            tries=$((tries + 1))
            rm -f "$errors"
            sleep 5
            continue
        fi
        cat "$errors" >&2
        rm -f "$errors"
        return 1
    done
}
