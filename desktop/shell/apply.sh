#!/bin/sh
# The picture the system under WaveOS gave each new account, its makers' gear, goes where it is
# that very picture and so was never chosen: the lock screen and Store showed it, and the login
# screen the face WaveOS gives an account without one.
gear=af13d059b5e642f82689b665bb0a205511aa05e7074f2391eff34fde4cace482
for face in "$HOME/.face.icon" "$HOME/.face"; do
    if [ -f "$face" ] && [ "$(sha256sum < "$face" | cut -d' ' -f1)" = "$gear" ]; then
        rm -f "$face"
    fi
done

# Search's file search: KDE's file index on, for file names only, which is quick and
# light. (balooctl6 enable does not return by itself; it has done its part in seconds.)
command -v balooctl6 >/dev/null || exit 0
baloo_run() { timeout 15 balooctl6 "$@" >/dev/null 2>&1 || true; }
baloo_run config set contentIndexing no
baloo_run enable
