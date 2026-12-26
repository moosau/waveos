#!/bin/sh
# Installs the WaveOS session integration from a built checkout (dev/VM use).
# Run from the repository root on the target Ubuntu system:  sh packaging/install-dev.sh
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
BUILD_DIR="${WAVEOS_BUILD_DIR:-$REPO/build}"
PORT_BUILD="${WAVEOS_BUILD_DIR:-$HOME/waveos-port-build}"

if [ ! -x "$BUILD_DIR/packages/waveos-fallback-shell/waveos-fallback-shell" ]; then
    echo "waveos-fallback-shell binary not found in $BUILD_DIR; build first (cmake -B build && cmake --build build)" >&2
    exit 1
fi

# Session entry point + desktop file + shell binaries
require_safe_tree "$REPO" "$REPO"
for f in \
    "$REPO/packaging/waveos-session" \
    "$REPO/packaging/waveos-session-apps" \
    "$REPO/packaging/wayland-sessions/waveos.desktop" \
    "$REPO/packaging/org.waveos.FallbackShell.desktop"; do
    if [ -e "$f" ] || [ -L "$f" ]; then
        require_safe_tree "$f" "$REPO"
    fi
done
sudo install -m 755 "$REPO/packaging/waveos-session" /usr/local/bin/waveos-session
sudo install -m 755 "$REPO/packaging/waveos-session-apps" /usr/local/bin/waveos-session-apps
sudo install -m 644 "$REPO/packaging/wayland-sessions/waveos.desktop" /usr/share/wayland-sessions/waveos.desktop
sudo install -m 644 "$REPO/packaging/org.waveos.FallbackShell.desktop" /usr/share/applications/org.waveos.FallbackShell.desktop
require_safe_tree "$BUILD_DIR/packages/waveos-fallback-shell" "$BUILD_DIR"
sudo ln -sf "$BUILD_DIR/packages/waveos-fallback-shell/waveos-fallback-shell" /usr/local/bin/waveos-fallback-shell
if [ -e "$BUILD_DIR/apps/gallery" ] || [ -L "$BUILD_DIR/apps/gallery" ]; then
    require_safe_tree "$BUILD_DIR/apps/gallery" "$BUILD_DIR"
fi
sudo ln -sf "$BUILD_DIR/apps/gallery/waveos-gallery" /usr/local/bin/waveos-gallery
if [ -x "$BUILD_DIR/apps/settings-compact/waveos-settings-compact" ]; then
    require_safe_tree "$BUILD_DIR/apps/settings-compact" "$BUILD_DIR"
    sudo ln -sf "$BUILD_DIR/apps/settings-compact/waveos-settings-compact" /usr/local/bin/waveos-settings-compact
fi

# First-party WaveOS apps (built with the project's install.sh stages)
for app in settings notes calculator clock calendar textedit stickies reminders contacts dictionary weather console files preview photos music systeminformation activitymonitor diskutility fontbook passwords voicememos store; do
    bin="$PORT_BUILD/$app/waveos-$app"
    if [ -x "$bin" ]; then
        require_safe_tree "$PORT_BUILD/$app" "$PORT_BUILD"
        sudo ln -sf "$bin" "/usr/local/bin/waveos-$app"
    fi
done

# WaveOS.Kit QML module (the GPU Liquid Glass shader kit) into Qt's import path, where the
# fallback shell, compact settings and gallery find it. Installed with CMake when the
# project is built with install rules; copy the built module as a fallback for in-tree builds.
QML_DIR="$(qtpaths6 --query QT_INSTALL_QML 2>/dev/null || echo /usr/lib/x86_64-linux-gnu/qt6/qml)"
KIT_SRC="$BUILD_DIR/packages/waveos-kit"
if [ -d "$KIT_SRC" ] && [ -f "$KIT_SRC/qmldir" ]; then
    require_safe_tree "$KIT_SRC" "$BUILD_DIR"
    sudo mkdir -p "$QML_DIR/WaveOS/Kit"
    for f in qmldir waveos-kit.qmltypes libwaveos-kit.so libwaveos-kitplugin.so; do
        [ -f "$KIT_SRC/$f" ] || continue
        require_safe_tree "$KIT_SRC/$f" "$BUILD_DIR"
        case "$f" in *.so) sudo install -m 755 "$KIT_SRC/$f" "$QML_DIR/WaveOS/Kit/$f" ;; *) sudo install -m 644 "$KIT_SRC/$f" "$QML_DIR/WaveOS/Kit/$f" ;; esac
    done
fi

# Shared wallpaper + app icon assets (used by waveos-settings-compact previews and icon fallbacks)
require_safe_tree "$REPO" "$REPO"
wallpaper="$REPO/packages/waveos-fallback-shell/assets/wallpaper-golden-gate.jpg"
if [ -e "$wallpaper" ] || [ -L "$wallpaper" ]; then
    require_safe_tree "$wallpaper" "$REPO"
fi
for f in "$REPO/packages/waveos-fallback-shell/assets/icons/"*.png; do
    if [ -e "$f" ] || [ -L "$f" ]; then
        require_safe_tree "$f" "$REPO"
    fi
done
sudo mkdir -p /usr/local/share/waveos-fallback/icons
sudo install -m 644 "$REPO/packages/waveos-fallback-shell/assets/wallpaper-golden-gate.jpg" /usr/local/share/waveos-fallback/wallpaper-golden-gate.jpg
sudo install -m 644 "$REPO/packages/waveos-fallback-shell/assets/CREDITS.md" /usr/local/share/waveos-fallback/CREDITS.md
sudo install -m 644 "$REPO/packages/waveos-fallback-shell/assets/icons/"*.png /usr/local/share/waveos-fallback/icons/

# KWin scripts. When the ported WaveOS shell is present its own KWin scripts own the
# global shortcuts (Meta+Space Search, screenshot keys, front-window app menus); the
# WaveOS fallback shortcut script stays installed but disabled to avoid clashes.
mkdir -p "$HOME/.local/share/kwin/scripts"
rm -rf "$HOME/.local/share/kwin/scripts/waveos-fallback-shortcuts"
cp -r "$REPO/packaging/kwin/waveos-fallback-shortcuts" "$HOME/.local/share/kwin/scripts/waveos-fallback-shortcuts"
WAVEOS_SRC="$REPO"
for script in search-key screenshot-key front-window; do
    if [ -d "$WAVEOS_SRC/desktop/$script" ]; then
        rm -rf "$HOME/.local/share/kwin/scripts/waveos-$script"
        cp -r "$WAVEOS_SRC/desktop/$script" "$HOME/.local/share/kwin/scripts/waveos-$script"
        kwriteconfig6 --file kwinrc --group Plugins --key "waveos-${script}Enabled" true
    fi
done

# KWin effects + decoration + shortcut scripts enabled in kwinrc
kwriteconfig6 --file kwinrc --group Plugins --key blurEnabled true
kwriteconfig6 --file kwinrc --group Plugins --key contrastEnabled true
if [ -x "$PORT_BUILD/shell/waveos-shell" ] || command -v waveos-shell >/dev/null 2>&1; then
    kwriteconfig6 --file kwinrc --group Plugins --key waveos-fallback-shortcutsEnabled false
else
    kwriteconfig6 --file kwinrc --group Plugins --key waveos-fallback-shortcutsEnabled true
fi
if [ -d "$PORT_BUILD/shell" ]; then
    require_safe_tree "$PORT_BUILD/shell" "$PORT_BUILD"
    if [ -e "$PORT_BUILD/shell/cmake_install.cmake" ] || [ -L "$PORT_BUILD/shell/cmake_install.cmake" ]; then
        require_safe_tree "$PORT_BUILD/shell/cmake_install.cmake" "$PORT_BUILD"
    fi
    sudo cmake --install "$PORT_BUILD/shell" >/dev/null 2>&1 || true
fi
kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key library org.kde.breeze
kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key theme Breeze

# Make WaveOS the default session for the user.
LOGIN="${SUDO_USER:-${USER:-}}"
case "$LOGIN" in
    ''|*[!A-Za-z0-9_.-]*) echo "refusing to configure an invalid login name: '$LOGIN'" >&2; exit 1 ;;
esac
sudo mkdir -p /var/lib/AccountsService/users
if [ -f "/var/lib/AccountsService/users/$LOGIN" ]; then
    sudo cp -- "/var/lib/AccountsService/users/$LOGIN" "/var/lib/AccountsService/users/$LOGIN.bak-waveos"
fi
acct_tmp="$(mktemp)"
printf '%s\n' '[User]' 'Session=waveos' 'XdgSession=waveos' 'SystemAccount=false' > "$acct_tmp"
sudo install -m 644 -o root -g root -- "$acct_tmp" "/var/lib/AccountsService/users/$LOGIN"
rm -f -- "$acct_tmp"
sudo systemctl restart accounts-daemon >/dev/null 2>&1 || true

echo "WaveOS session installed."
echo "  Wayland session : waveos.desktop (/usr/share/wayland-sessions)"
echo "  Session launcher: /usr/local/bin/waveos-session"
echo "  Shell binary    : /usr/local/bin/waveos-fallback-shell -> $BUILD_DIR/packages/waveos-fallback-shell/waveos-fallback-shell"
echo "Log out and choose 'WaveOS' (or reboot for GDM auto-login) to start the shell."
