#!/bin/sh
# Gives this account's GTK apps the WaveOS title bar buttons and the WaveOS shapes of the
# controls inside a window, and its GTK 4 apps the WaveOS sidebar. Run as the desktop user.
# Apps pick it up when they are next started.
set -eu
here=$(cd "$(dirname "$0")" && pwd)

# Where GTK apps read their settings from: the account's own directory, and one for each
# app installed as a snap, which cannot see the account's.
settings="${XDG_CONFIG_HOME:-$HOME/.config}"
for snap in "$HOME"/snap/*/current/.config; do
    [ -d "$snap" ] && settings="$settings $snap"
done

# Each GTK version's own file of WaveOS rules, by the directory it is read from.
for place in $settings; do
for rules in gtk-4.0:waveos.css gtk-3.0:waveos-gtk3.css; do
    config="$place/${rules%%:*}"
    install -Dm644 "$here/${rules##*:}" "$config/waveos.css"
    case "$config" in
        */snap/firefox/*/gtk-3.0) cat "$here/firefox/window-gtk3.css" >> "$config/waveos.css" ;;
    esac
    # The signs in the window buttons, which the rules name by this path.
    install -Dm644 -t "$config/waveos-buttons" "$here"/buttons/*.svg
    # Plasma keeps its own lines in gtk.css and leaves the rest alone.
    touch "$config/gtk.css"
    grep -qxF "@import 'waveos.css';" "$config/gtk.css" || printf "\n@import 'waveos.css';\n" >> "$config/gtk.css"
done
done

# Firefox is WaveOS's Browser: it draws its title bar itself, and each of its profiles gets
# the WaveOS buttons for it and Browser's toolbar, tabs and Start Page (firefox/browser.css,
# userContent.css, user.js). A profile made later gets them when this is run again. Snap
# Firefox keeps profiles under snap/firefox/.
#
# An account that has never started Firefox has no profile yet, and the first window it
# opened would be Firefox's own: one is made for it here, which Firefox takes as its own at
# its first start (it claims the default profile when none is tied to its install yet).
if [ -x /snap/bin/firefox ]; then
    first="$HOME/snap/firefox/common/.mozilla/firefox"
else
    first="$HOME/.mozilla/firefox"
fi
if command -v firefox > /dev/null && [ ! -f "$first/profiles.ini" ]; then
    mkdir -p "$first/waveos.default-release"
    printf '%s\n' '[Profile0]' 'Name=default-release' 'IsRelative=1' 'Path=waveos.default-release' 'Default=1' '' \
        '[General]' 'StartWithLastProfile=1' 'Version=2' > "$first/profiles.ini"
    : > "$first/waveos.default-release/prefs.js"
fi
for root in "$HOME"/snap/firefox/common/.mozilla/firefox "$HOME"/.mozilla/firefox; do
    [ -d "$root" ] || continue
    for profile in "$root"/*/; do
        [ -d "$profile" ] || continue
        # Skip the directories Firefox keeps beside profiles.
        case "$(basename "$profile")" in
            "Crash Reports"|"Pending Pings"|"Profile Groups") continue ;;
        esac
        [ -f "${profile}prefs.js" ] || [ -f "${profile}times.json" ] || continue
        # The style sheet and pictures of the browser went by other names in the release
        # before this one: the old files go, or they stay beside the new ones.
        rm -rf "${profile}chrome/waveos-safari"
        rm -f "${profile}chrome/safari.css"
        install -Dm644 -t "${profile}chrome" "$here/firefox/userChrome.css" "$here/firefox/browser.css" \
            "$here/firefox/userContent.css"
        install -Dm644 -t "${profile}chrome/waveos-buttons" "$here"/buttons/*.svg
        install -Dm644 -t "${profile}chrome/waveos-browser" "$here"/firefox/browser/*.svg
        # WaveOS's preferences (user.js), between marks in the profile's user.js, so that the
        # account's own lines there stay and WaveOS's are replaced whole each time. (The
        # stylesheet one is locked by policies.json too, where that is read.)
        touch "${profile}user.js"
        sed -i -e '/^\/\/ WaveOS begin$/,/^\/\/ WaveOS end$/d' \
            -e '/^user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);$/d' "${profile}user.js"
        { echo '// WaveOS begin'; cat "$here/firefox/user.js"; echo '// WaveOS end'; } >> "${profile}user.js"
        # Browser's toolbar order (firefox/toolbar.json: sidebar and the small arrow, Back and
        # Forward, the address field with Reload, New Tab and the tab overview), for a profile
        # whose toolbar has never been arranged; one the account arranged itself is left as it
        # is, but for the arrow below.
        prefs="${profile}prefs.js"
        [ -f "$prefs" ] || continue
        if ! grep -q '"browser.uiCustomization.state"' "$prefs"; then
            state=$(tr -d '\n' < "$here/firefox/toolbar.json" | sed 's/\\/\\\\/g; s/"/\\"/g')
            printf 'user_pref("browser.uiCustomization.state", "%s");\n' "$state" >> "$prefs"
        # The small arrow (Firefox's Library button) came later: a toolbar made before is given
        # it once, after its sidebar button, where that still is and the arrow is nowhere yet.
        # That it was is kept beside the toolbar in the same file, so an account that takes the
        # arrow out has it stay out, and one whose Firefox was open just now, which writes the
        # file anew as it quits, gets it the next time.
        elif ! grep -q '"waveos.toolbar.arrow"' "$prefs"; then
            sed -i '/"browser.uiCustomization.state"/{/library-button/!s/\(\\"nav-bar\\":\[[^]]*\\"sidebar-button\\"\)/\1,\\"library-button\\"/}' "$prefs"
        fi
        # The mark that Firefox's own change of 2021 is done: without it a toolbar written here
        # and not opened yet has both buttons at its start taken out again.
        grep -q '"browser.proton.toolbar.version"' "$prefs" ||
            echo 'user_pref("browser.proton.toolbar.version", 3);' >> "$prefs"
        grep -q '"waveos.toolbar.arrow"' "$prefs" ||
            echo 'user_pref("waveos.toolbar.arrow", true);' >> "$prefs"
    done
done

# The buttons at the left, close, minimise and maximise. Plasma tells GTK where they go only when its
# own button setting changes, which here it never does.
gsettings set org.gnome.desktop.wm.preferences button-layout 'close,minimize,maximize:'
for version in gtk-3.0 gtk-4.0; do
    settings="${XDG_CONFIG_HOME:-$HOME/.config}/$version/settings.ini"
    # A new account has no such file yet; the desktop writes it with the order above.
    if [ -f "$settings" ]; then
        sed -i 's/^gtk-decoration-layout=.*/gtk-decoration-layout=close,minimize,maximize:/' "$settings"
    fi
done

if gsettings list-schemas 2> /dev/null | grep -qx org.gtk.gtk4.Settings.FileChooser; then
    gsettings set org.gtk.gtk4.Settings.FileChooser sort-directories-first false
fi
