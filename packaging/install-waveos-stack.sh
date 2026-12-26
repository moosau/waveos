#!/bin/sh
# Installs the ported WaveOS suite and wires it into the WaveOS session:
#   - first-party apps (waveos-* binaries, .desktop entries, D-Bus services)
#   - WaveOS icon themes (light/dark) and app-icon metadata
#   - the WaveOS shell (Menu Bar, Dock, Control Center, Search, Notification Center, widgets)
#   - desktop defaults for WaveOS: clean desktop widgets, rich Dock launchers, WaveOS icons
# Run on the VM as the desktop user after the WaveOS apps and shell have been built:
#   sh packaging/install-waveos-stack.sh
set -eu

# Refuse to feed a caller-writable, foreign-owned or symlinked tree to sudo.
# This checks ownership and POSIX mode bits (not ACLs); it blocks other local
# accounts from swapping build/checkout files before the privileged install.
WAVEOS_UID="$(id -u)"
case "$WAVEOS_UID" in
    ''|*[!0-9]*) echo "refusing to install: cannot determine invoking uid" >&2; exit 1 ;;
esac

fail_unsafe() {
    echo "refusing privileged operation from unsafe path: $*" >&2
    exit 1
}

# safe_check_dir DIR [allow-root-sticky]
# Dir must be owned by the invoking user or root and not group/world writable.
# allow-root-sticky is used only for ancestors above the trust root (e.g. /tmp).
safe_check_dir() {
    _safe_dir=$1
    _safe_allow_sticky=${2:-0}
    _safe_stat="$(stat -L -c '%u %a' -- "$_safe_dir" 2>/dev/null)" || \
        fail_unsafe "cannot stat directory '$_safe_dir'"
    _safe_owner=${_safe_stat%% *}
    _safe_full_mode=${_safe_stat#* }
    case "$_safe_owner" in
        ''|*[!0-9]*) fail_unsafe "cannot determine owner of directory '$_safe_dir'" ;;
    esac
    if [ "$_safe_owner" != "$WAVEOS_UID" ] && [ "$_safe_owner" != 0 ]; then
        fail_unsafe "directory '$_safe_dir' is owned by uid $_safe_owner (expected uid $WAVEOS_UID or root)"
    fi
    _safe_mode=$_safe_full_mode
    while [ "${#_safe_mode}" -gt 3 ]; do
        _safe_mode=${_safe_mode#?}
    done
    case "$_safe_mode" in
        [0-7][0-7][0-7]) ;;
        *) fail_unsafe "cannot determine permissions of directory '$_safe_dir' (mode '$_safe_full_mode')" ;;
    esac
    case "$_safe_mode" in
        ?[2367]?|??[2367])
            if [ "$_safe_allow_sticky" = 1 ] && [ "$_safe_owner" = 0 ]; then
                case "$_safe_full_mode" in
                    [1357][0-7][0-7][0-7]) ;;
                    *) fail_unsafe "directory '$_safe_dir' is group/world writable (mode $_safe_full_mode)" ;;
                esac
            else
                fail_unsafe "directory '$_safe_dir' is group/world writable (mode $_safe_full_mode)"
            fi
            ;;
    esac
}

# require_safe_tree PATH [ROOT]
# PATH must exist and live under ROOT (default: PATH). Reject symlinked path
# components from ROOT down, unsafe ROOT/ancestors, and any file/directory under
# PATH not owned by the invoking user or root or writable by group/other.
require_safe_tree() {
    [ "$#" -ge 1 ] && [ "$#" -le 2 ] || fail_unsafe "require_safe_tree needs PATH [ROOT]"
    _rst_path=$1
    _rst_root=${2:-$1}
    case "$_rst_path" in
        /*) ;;
        *) _rst_path="$(pwd -P)/$_rst_path" ;;
    esac
    case "$_rst_root" in
        /*) ;;
        *) _rst_root="$(pwd -P)/$_rst_root" ;;
    esac
    case "/$_rst_path/" in
        */../*) fail_unsafe "path contains '..': '$_rst_path'" ;;
    esac
    case "/$_rst_root/" in
        */../*) fail_unsafe "trust root contains '..': '$_rst_root'" ;;
    esac
    while [ "$_rst_path" != / ] && [ "${_rst_path%/}" != "$_rst_path" ]; do
        _rst_path=${_rst_path%/}
    done
    while [ "$_rst_root" != / ] && [ "${_rst_root%/}" != "$_rst_root" ]; do
        _rst_root=${_rst_root%/}
    done
    if [ "$_rst_root" = / ]; then
        case "$_rst_path" in
            /*) ;;
            *) fail_unsafe "path '$_rst_path' is not absolute" ;;
        esac
    else
        case "$_rst_path" in
            "$_rst_root"|"$_rst_root"/*) ;;
            *) fail_unsafe "path '$_rst_path' is not inside trust root '$_rst_root'" ;;
        esac
    fi
    [ -L "$_rst_root" ] && fail_unsafe "trust root '$_rst_root' is a symlink"
    [ -d "$_rst_root" ] || fail_unsafe "trust root '$_rst_root' is not an existing directory"
    [ -L "$_rst_path" ] && fail_unsafe "path '$_rst_path' is a symlink"
    [ -e "$_rst_path" ] || fail_unsafe "path '$_rst_path' does not exist"
    safe_check_dir "$_rst_root" 0

    _rst_cur=$_rst_root
    _rst_rest=${_rst_path#"$_rst_root"}
    if [ "$_rst_root" = / ]; then
        _rst_cur=
        _rst_rest=$_rst_path
    fi
    while [ -n "$_rst_rest" ]; do
        while [ -n "$_rst_rest" ] && [ "${_rst_rest#/}" != "$_rst_rest" ]; do
            _rst_rest=${_rst_rest#/}
        done
        [ -n "$_rst_rest" ] || break
        _rst_comp=${_rst_rest%%/*}
        _rst_rest=${_rst_rest#"$_rst_comp"}
        if [ "$_rst_comp" = .. ]; then
            fail_unsafe "path component '..' in '$_rst_path'"
        fi
        if [ "$_rst_cur" = / ]; then
            _rst_cur="/$_rst_comp"
        else
            _rst_cur="$_rst_cur/$_rst_comp"
        fi
        [ -L "$_rst_cur" ] && fail_unsafe "symlinked path component '$_rst_cur'"
        [ -e "$_rst_cur" ] || fail_unsafe "path component '$_rst_cur' does not exist"
        if [ "$_rst_cur" != "$_rst_path" ]; then
            [ -d "$_rst_cur" ] || fail_unsafe "path component '$_rst_cur' is not a directory"
            safe_check_dir "$_rst_cur" 0
        fi
    done

    if [ "$_rst_root" != / ]; then
        _rst_parent=$(dirname -- "$_rst_root")
        while :; do
            safe_check_dir "$_rst_parent" 1
            [ "$_rst_parent" = / ] && break
            _rst_next=$(dirname -- "$_rst_parent")
            [ "$_rst_next" = "$_rst_parent" ] && break
            _rst_parent=$_rst_next
        done
    fi

    _rst_bad="$(find -P "$_rst_path" -xdev \( ! -uid "$WAVEOS_UID" ! -uid 0 \) -print 2>/dev/null)" || \
        fail_unsafe "could not inspect ownership under '$_rst_path'"
    [ -z "$_rst_bad" ] || fail_unsafe "path(s) under '$_rst_path' are not owned by uid $WAVEOS_UID or root"
    _rst_bad="$(find -P "$_rst_path" -xdev ! -type l -perm /022 -print 2>/dev/null)" || \
        fail_unsafe "could not inspect permissions under '$_rst_path'"
    [ -z "$_rst_bad" ] || fail_unsafe "path(s) under '$_rst_path' are group/world writable"
}

REPO="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd -P)"
BUILD="${WAVEOS_BUILD_DIR:-$HOME/waveos-port-build}"
APPS="settings notes calculator clock calendar textedit stickies reminders contacts dictionary weather console files preview photos music systeminformation activitymonitor diskutility fontbook passwords voicememos store"

installed_apps=0
for app in $APPS; do
    if [ -x "$BUILD/$app/waveos-$app" ]; then
        require_safe_tree "$BUILD/$app" "$BUILD"
        if [ -e "$BUILD/$app/cmake_install.cmake" ] || [ -L "$BUILD/$app/cmake_install.cmake" ]; then
            require_safe_tree "$BUILD/$app/cmake_install.cmake" "$BUILD"
        fi
        sudo cmake --install "$BUILD/$app" >/dev/null 2>&1 || true
        installed_apps=$((installed_apps + 1))
    fi
done
echo "Installed $installed_apps WaveOS apps from $BUILD"

if [ -x "$BUILD/shell/waveos-shell" ]; then
    require_safe_tree "$BUILD/shell" "$BUILD"
    if [ -e "$BUILD/shell/cmake_install.cmake" ] || [ -L "$BUILD/shell/cmake_install.cmake" ]; then
        require_safe_tree "$BUILD/shell/cmake_install.cmake" "$BUILD"
    fi
    sudo cmake --install "$BUILD/shell" >/dev/null
    echo "Installed the WaveOS shell"
fi

# Icon themes and launcher-icon overrides (needs python3-gi, python3-pil, librsvg2-common).
ICON_INSTALL=""
ICON_ROOT=""
if [ -f "$REPO/system/icons/install.sh" ]; then
    ICON_INSTALL="$REPO/system/icons/install.sh"
    ICON_ROOT="$REPO"
elif [ -f "$HOME/waveos-port/system/icons/install.sh" ]; then
    ICON_INSTALL="$HOME/waveos-port/system/icons/install.sh"
    ICON_ROOT="$HOME/waveos-port"
fi
if [ -n "$ICON_INSTALL" ]; then
    require_safe_tree "$ICON_ROOT" "$ICON_ROOT"
    require_safe_tree "$ICON_INSTALL" "$ICON_ROOT"
    sudo sh "$ICON_INSTALL" >/dev/null 2>&1 || echo "warning: WaveOS icon install failed (install icons from system/icons)" >&2
fi
kwriteconfig6 --file kdeglobals --group Icons --key Theme WaveOS

# Clean desktop by default (no desktop widgets); Notification Center widgets stay available.
mkdir -p "$HOME/.config/waveos"
if [ ! -f "$HOME/.config/waveos/widgets.json" ]; then
    printf '{"widgets": []}\n' > "$HOME/.config/waveos/widgets.json"
fi

# Dock: WaveOS's own Dock.qml, icon kit and defaults (shell/src/DockStore.cpp `kept`).
# Files, Apps, then the original pinned apps — Browser (Firefox), Store, Photos, Calendar,
# Notes, Calculator, Music, TextEdit, Clock, Terminal (Konsole), Preview, Weather, Settings
# — and after the separator Downloads and the Trash. 50 px icons, 31% magnification.
FIREFOX_ID="firefox_firefox.desktop"
for d in /usr/local/share/applications /usr/share/applications /var/lib/snapd/desktop/applications; do
    [ -f "$d/firefox_firefox.desktop" ] && FIREFOX_ID="firefox_firefox.desktop"
done
for d in /usr/local/share/applications /usr/share/applications; do
    if [ ! -f "$d/firefox_firefox.desktop" ] && [ -f "$d/firefox.desktop" ]; then FIREFOX_ID="firefox.desktop"; fi
done
# WaveOS's Terminal is Konsole; fall back to the WaveOS Console app on minimal installs.
TERMINAL_ID="org.kde.konsole.desktop"
if [ ! -f /usr/share/applications/org.kde.konsole.desktop ] \
   && [ ! -f /usr/local/share/applications/org.kde.konsole.desktop ]; then
    TERMINAL_ID="org.waveos.Console.desktop"
fi

if [ ! -f "$HOME/.config/waveosdockrc" ] || ! grep -q '^launchers=' "$HOME/.config/waveosdockrc"; then
    kwriteconfig6 --file waveosdockrc --group General --key iconSize 50
    kwriteconfig6 --file waveosdockrc --group General --key magnification 31
    kwriteconfig6 --file waveosdockrc --group General --key showIndicators true
    kwriteconfig6 --file waveosdockrc --group General --key animateLaunch true
    kwriteconfig6 --file waveosdockrc --group General --key position bottom
    kwriteconfig6 --file waveosdockrc --group General --key autoHide false
    kwriteconfig6 --file waveosdockrc --group General --key launchers \
"applications:${FIREFOX_ID},applications:org.waveos.Store.desktop,applications:org.waveos.Photos.desktop,applications:org.waveos.Calendar.desktop,applications:org.waveos.Notes.desktop,applications:org.waveos.Calculator.desktop,applications:org.waveos.Music.desktop,applications:org.waveos.TextEdit.desktop,applications:org.waveos.Clock.desktop,applications:${TERMINAL_ID},applications:org.waveos.Preview.desktop,applications:org.waveos.Weather.desktop,applications:waveos-settings.desktop"
fi

kbuildsycoca6 --noincremental >/dev/null 2>&1 || true
sudo update-desktop-database /usr/share/applications >/dev/null 2>&1 || true
echo "WaveOS stack ready. Re-login (or restart GDM) to start the WaveOS shell session."
