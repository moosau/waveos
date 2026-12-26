#!/bin/sh
# Replaces the pictures of Plasma's default wallpaper, "Next", with this directory's: one
# for the light look and one for the dark. Whatever falls back to the default wallpaper
# shows them from then on: new accounts, and the login and lock screens. Run as root.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
package=/usr/share/wallpapers/Next/contents
# The directory and the name Settings shows it by (shared/wallpaper/Wallpapers.cpp).
NAME=Wave

for look in images images_dark; do
    # Plasma shows whichever picture in the directory fits the screen best, so the stock
    # ones cannot stay beside ours. Diverted, so that an update of breeze-wallpaper does
    # not bring them back, and out of the directory: it goes by the size a file is named for,
    # whatever its name ends in, and "5120x2880.png.stock", where they were put before, was
    # the desktop of a new account until its wallpaper was set.
    aside=/usr/share/waveos/stock/Next/$look
    install -d "$aside"
    for stock in "$package/$look"/*.png.stock; do
        [ -e "$stock" ] || continue
        dpkg-divert --quiet --rename --remove "${stock%.stock}"
    done
    for stock in "$package/$look"/*.png; do
        [ -e "$stock" ] || continue
        dpkg-divert --quiet --rename --divert "$aside/$(basename "$stock")" --add "$stock"
    done
    install -m644 "$here/$look"/* "$package/$look/"
done

# The same two pictures as a wallpaper Settings offers: one that follows the appearance.
# A wallpaper there is a directory named as it is shown, holding "light" and "dark".
library=/usr/share/waveos/wallpapers
# What older releases put in the library under names that are not the ones they go by now:
# the wallpaper that came with WaveOS, pictures and a film whose source was not known, and
# wallpapers fetched from another maker's servers. Exact names only.
rm -rf "$library/Tahoe" "$library/aerials"
rm -f "$library/photos/Stag at Dusk.jpg" "$library/photos/Stag in Tall Grass.jpg" \
    "$library/videos/Drone shot of Mont-rebei.mp4" "$library/stills/Drone shot of Mont-rebei.mp4.jpg"
install -d "$library/$NAME"
for look in images:light images_dark:dark; do
    picture=$(ls "$here/${look%%:*}" | head -n 1)
    ln -sf "$package/${look%%:*}/$picture" "$library/$NAME/${look##*:}.${picture##*.}"
done

# Single pictures, the same in either appearance. Settings lists them with the account's photos.
if [ -d "$here/photos" ]; then
    install -d "$library/photos"
    install -m644 "$here/photos/"* "$library/photos/"
fi

# Videos play on the lock screen and in the screen saver. The still is the desktop picture.
if [ -d "$here/videos" ]; then
    install -d "$library/videos" "$library/stills"
    install -m644 "$here/videos/"* "$library/videos/"
    install -m644 "$here/stills/"* "$library/stills/"
fi
