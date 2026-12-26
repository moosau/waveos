#!/bin/sh
# Turns an Ubuntu install with KDE Plasma into WaveOS: builds every component in this repo
# and installs it, in the order they depend on each other. Run as root, from a checkout
# owned by the desktop user:
#
#   sudo sh install.sh            everything
#   sudo sh install.sh <stage>... only the stages named; see STAGES below
#
# Afterwards each account runs apply.sh once, and logs out and in.
# Building needs deb-src entries in apt's sources and takes the better part of an hour.
#
# Ready-built: with WAVEOS_PREBUILT=1 and WAVEOS_BUILD_DIR naming a build directory made
# already (a release's bundle, see scripts/release-build.sh), nothing is compiled and no
# tools to build with are installed: each stage only installs what was built there. The
# build directory has to sit at the path it was built at, beside this checkout at its own.
set -eu
repo=$(cd "$(dirname "$0")" && pwd)

# Who builds: nothing is compiled as root.
builder=${SUDO_USER:-$(stat -c %U "$repo")}
home=$(getent passwd "$builder" | cut -d: -f6)
build_dir=${WAVEOS_BUILD_DIR:-$home/waveos-build}
prebuilt=${WAVEOS_PREBUILT:-}

STAGES="dependencies login windows widgets design calculator files textedit preview store activitymonitor console diskutility systeminformation clock notes stickies passwords calendar contacts reminders photos music weather fontbook dictionary voicememos settings shell setup dock desktop screens system"

# The Ubuntu source packages this repo changes; their build dependencies are needed.
PATCHED_SOURCES="sddm kscreenlocker breeze kf6-kwidgetsaddons kf6-kcoreaddons systemsettings"
# What the components that are compiled here from their own source need.
BUILD_TOOLS="build-essential cmake extra-cmake-modules devscripts ccache python3-pil python3-gi
             gir1.2-gdkpixbuf-2.0 librsvg2-common
             libkdecorations3-dev kwin-dev libplasma-dev plasma-workspace-dev
             qt6-base-dev qt6-declarative-dev qt6-shadertools-dev qt6-multimedia-dev libkf6windowsystem-dev
             libkf6idletime-dev libwayland-dev wayland-protocols plasma-wayland-protocols libdrm-dev
             libplasmaactivities-dev libplasmaactivitiesstats-dev libksysguard-dev
             libkf6coreaddons-dev libkf6i18n-dev libkf6service-dev libkf6config-dev
             libkf6configwidgets-dev libkf6notifications-dev libkf6kio-dev
             libkf6bookmarks-dev libkf6baloo-dev libsystemd-dev qt6-pdf-dev libappstreamqt-dev libpackagekitqt6-dev
             libxcb-composite0-dev libxcb-damage0-dev libxcb-randr0-dev libxcb-shape0-dev
             libxcb-xfixes0-dev libxcb-glx0-dev libxcb-icccm4-dev libxcb-keysyms1-dev
             libxcb-res0-dev libxcb-cursor-dev libxcb-present-dev libxcb-sync-dev
             libxcb-shm0-dev libxcb-xinput-dev"
# What WaveOS's own programs need to run. fonts-inter is the interface font (Inter, and
# Inter Display for large titles; system/fixed-look makes it the system's).
RUNTIME="qml6-module-qtquick-controls qml6-module-qtquick-effects qml6-module-qtquick-shapes
         qml6-module-org-kde-layershell qml6-module-qtmultimedia qml6-module-qtquick-dialogs
         qml6-module-qtcore qml6-module-qt-labs-platform qml6-module-qt-labs-folderlistmodel qml6-module-org-kde-kirigami qml6-module-qtquick-pdf kio-extras ffmpegthumbs fonts-liberation
         fonts-inter plocate systemd-coredump openssl"
# What they are better with, and do without: ffmpeg makes a video wallpaper one the computer
# plays smoothly (shell/film/waveos-film). An update from a file, with no network to fetch it
# from, is not stopped by it.
WANTED="ffmpeg"
# What installing uses, built or ready-built: cmake --install, and the pictures the icon
# themes and the boot splash are drawn into.
INSTALL_TOOLS="cmake python3-pil python3-gi gir1.2-gdkpixbuf-2.0 librsvg2-common"

# Every program is compiled through ccache, which keeps what it compiled under the
# builder's home and gives it back for any file that has not changed since: an update
# that changes a few files compiles those few. (An update unpacks every file anew, so
# without it all of them would be compiled again.) It is told not to mind that.
as_builder() {
    # Ready-built: every build is done already, and only installing is left.
    [ -z "$prebuilt" ] || return 0
    if command -v ccache > /dev/null; then
        set -- env CCACHE_DIR="$home/.cache/ccache" CMAKE_C_COMPILER_LAUNCHER=ccache CMAKE_CXX_COMPILER_LAUNCHER=ccache \
            CCACHE_SLOPPINESS=include_file_mtime,include_file_ctime,time_macros CCACHE_MAXSIZE=8G "$@"
    fi
    runuser -u "$builder" -- env HOME="$home" WAVEOS_BUILD_DIR="$build_dir" "$@"
}

# What the tools to build with were last installed for: the lists below and Ubuntu's
# versions of the sources this repo changes. While neither changes, there is nothing to
# install, and asking apt takes minutes.
tools_installed=/var/lib/waveos/build-tools
tools_wanted() {
    {
        echo $BUILD_TOOLS $INSTALL_TOOLS $RUNTIME $PATCHED_SOURCES
        for source in $PATCHED_SOURCES; do
            apt-cache showsrc --only-source "$source" 2> /dev/null | sed -n 's/^Version: //p' | sort -V | tail -n 1
        done
    } | sha256sum | cut -d' ' -f1
}

wanted() {
    # shellcheck disable=SC2086
    dpkg-query -W -f='${db:Status-Abbrev}${Package}\n' $WANTED 2>&1 | grep -qv '^ii ' || return 0
    apt-get update -qq -o DPkg::Lock::Timeout=900 -o Acquire::Retries=0 -o Acquire::http::Timeout=20 || true
    # shellcheck disable=SC2086
    DEBIAN_FRONTEND=noninteractive apt-get install -y -o DPkg::Lock::Timeout=900 -o Acquire::Retries=0 -o Acquire::http::Timeout=20 --no-remove $WANTED \
        || echo "Not installed, and done without until the next update: $WANTED" >&2
}

dependencies() {
    needed
    wanted
}

needed() {
    if [ -n "$prebuilt" ]; then
        export DEBIAN_FRONTEND=noninteractive
        # Every package installed ("ii"); one apt has never heard of is said on stderr.
        # shellcheck disable=SC2086
        if ! dpkg-query -W -f='${db:Status-Abbrev}${Package}\n' $INSTALL_TOOLS $RUNTIME 2>&1 | grep -qv '^ii '; then
            echo "What WaveOS needs to run is installed already"
            return
        fi
        apt-get update -qq -o DPkg::Lock::Timeout=900
        # shellcheck disable=SC2086
        apt-get install -y -o DPkg::Lock::Timeout=900 --no-remove $INSTALL_TOOLS $RUNTIME
        return
    fi
    if [ -f "$tools_installed" ] && [ "$(cat "$tools_installed")" = "$(tools_wanted)" ] && command -v ccache > /dev/null; then
        echo "The tools to build with are installed already"
        return
    fi
    export DEBIAN_FRONTEND=noninteractive
    apt-get update -qq -o DPkg::Lock::Timeout=900
    # shellcheck disable=SC2086
    apt-get install -y -o DPkg::Lock::Timeout=900 --no-remove $BUILD_TOOLS $INSTALL_TOOLS $RUNTIME
    # Never let resolving build dependencies remove anything: with a patched package
    # installed, apt's idea of mending can be to remove the desktop.
    # shellcheck disable=SC2086
    apt-get build-dep -y -o DPkg::Lock::Timeout=900 --no-remove $PATCHED_SOURCES
    install -d /var/lib/waveos
    tools_wanted > "$tools_installed"
}

# The login screen and the lock screen: one interface, built into both programs.
login() {
    as_builder sh "$repo/login/sddm/build.sh"
    sh "$repo/login/sddm/install.sh" "$build_dir/sddm"
    as_builder sh "$repo/login/kscreenlocker/build.sh"
    sh "$repo/login/kscreenlocker/install.sh" "$build_dir/kscreenlocker"
    sh "$repo/login/wallpaper/install.sh"
}

# The frame around every window.
windows() {
    as_builder sh "$repo/windows/build.sh"
    sh "$repo/windows/install.sh" "$build_dir/decoration"
}

# What is drawn inside windows: controls, menus, alerts, and Settings; and a mend to a
# library under all of KDE's programs.
widgets() {
    for component in breeze:breeze-package kwidgetsaddons:kwidgetsaddons kcoreaddons:kcoreaddons systemsettings:systemsettings; do
        as_builder sh "$repo/widgets/${component%%:*}/build.sh"
        sh "$repo/widgets/${component%%:*}/install.sh" "$build_dir/${component##*:}"
    done
}

# The design system WaveOS's own programs draw with: the WaveOS.Design QML module (its tokens,
# and controls made of them), and a gallery of its controls.
design() {
    as_builder sh "$repo/shared/design/build.sh"
    sh "$repo/shared/design/install.sh" "$build_dir/design"
    design_installed=1
}

# Calculator, Files, TextEdit, Preview, the Store, Settings, the shell, setup and the Dock's stacks draw with WaveOS.Design. Asked for on their own,
# they have it built and installed first, so it is never older than they are; once a run
# has done that, it is not done again.
design_installed=
needs_design() {
    [ -n "$design_installed" ] || design
}

# WaveOS's own Calculator, in place of KDE's KCalc.
calculator() {
    needs_design
    as_builder sh "$repo/calculator/build.sh"
    sh "$repo/calculator/install.sh" "$build_dir/calculator"
}

# WaveOS's own Files, in place of GNOME's Files (Nautilus).
files() {
    needs_design
    as_builder sh "$repo/files/build.sh"
    sh "$repo/files/install.sh" "$build_dir/files"
}

# WaveOS's own TextEdit, in place of KDE's Kate.
textedit() {
    needs_design
    as_builder sh "$repo/textedit/build.sh"
    sh "$repo/textedit/install.sh" "$build_dir/textedit"
}

# WaveOS's own Clock (World Clock, Alarms, Stopwatch, Timers), in place of GNOME's.
clock() {
    needs_design
    as_builder sh "$repo/clock/build.sh"
    sh "$repo/clock/install.sh" "$build_dir/clock"
}

# WaveOS's own Notes, its notes kept on the computer.
notes() {
    needs_design
    as_builder sh "$repo/notes/build.sh"
    sh "$repo/notes/install.sh" "$build_dir/notes"
}

# WaveOS's own Stickies, coloured notes on the desktop.
stickies() {
    needs_design
    as_builder sh "$repo/stickies/build.sh"
    sh "$repo/stickies/install.sh" "$build_dir/stickies"
}

# WaveOS's own Preview, in place of KDE's Okular and Gwenview.
preview() {
    needs_design
    as_builder sh "$repo/preview/build.sh"
    sh "$repo/preview/install.sh" "$build_dir/preview"
}

# WaveOS's own Passwords, which is also its Keyring Access.
passwords() {
    needs_design
    as_builder sh "$repo/passwords/build.sh"
    sh "$repo/passwords/install.sh" "$build_dir/passwords"
}

# WaveOS's own Calendar, and the agent that tells of events and reminders when they are
# due, in place of Evolution's alarm notifier. Its calendars are Evolution Data Server's.
calendar() {
    needs_design
    as_builder sh "$repo/calendar/build.sh"
    sh "$repo/calendar/install.sh" "$build_dir/calendar"
}

# WaveOS's own Contacts, its address books Evolution Data Server's.
contacts() {
    needs_design
    as_builder sh "$repo/contacts/build.sh"
    sh "$repo/contacts/install.sh" "$build_dir/contacts"
}

# WaveOS's own Reminders, its lists Evolution Data Server's task lists.
reminders() {
    needs_design
    as_builder sh "$repo/reminders/build.sh"
    sh "$repo/reminders/install.sh" "$build_dir/reminders"
}

# WaveOS's own Store, in place of KDE's Discover.
store() {
    needs_design
    as_builder sh "$repo/store/build.sh"
    sh "$repo/store/install.sh" "$build_dir/store"
}

# WaveOS's own Photos: the library of the pictures and videos in Pictures.
photos() {
    needs_design
    as_builder sh "$repo/photos/build.sh"
    sh "$repo/photos/install.sh" "$build_dir/photos"
}

# WaveOS's own Music, in place of KDE's Elisa.
music() {
    needs_design
    as_builder sh "$repo/music/build.sh"
    sh "$repo/music/install.sh" "$build_dir/music"
}

# WaveOS's own Weather: forecasts from Open-Meteo, kept for the desktop's Weather widgets too.
weather() {
    needs_design
    as_builder sh "$repo/weather/build.sh"
    sh "$repo/weather/install.sh" "$build_dir/weather"
}

# WaveOS's own Font Book, which also installs the font files opened in Files.
fontbook() {
    needs_design
    as_builder sh "$repo/fontbook/build.sh"
    sh "$repo/fontbook/install.sh" "$build_dir/fontbook"
}

# WaveOS's own Dictionary: Wiktionary and Wikipedia, online, and the system's word list.
dictionary() {
    needs_design
    as_builder sh "$repo/dictionary/build.sh"
    sh "$repo/dictionary/install.sh" "$build_dir/dictionary"
}

# WaveOS's own Voice Memos.
voicememos() {
    needs_design
    as_builder sh "$repo/voicememos/build.sh"
    sh "$repo/voicememos/install.sh" "$build_dir/voicememos"
}

# WaveOS's own Activity Monitor, in place of KDE's System Monitor.
activitymonitor() {
    needs_design
    as_builder sh "$repo/activitymonitor/build.sh"
    sh "$repo/activitymonitor/install.sh" "$build_dir/activitymonitor"
}

# WaveOS's own Console: the system's log and crash reports.
console() {
    needs_design
    as_builder sh "$repo/console/build.sh"
    sh "$repo/console/install.sh" "$build_dir/console"
}

# WaveOS's own Disk Utility, in place of KDE's Partition Manager.
diskutility() {
    needs_design
    as_builder sh "$repo/diskutility/build.sh"
    sh "$repo/diskutility/install.sh" "$build_dir/diskutility"
}

# WaveOS's own System Information: the computer's report.
systeminformation() {
    needs_design
    as_builder sh "$repo/systeminformation/build.sh"
    sh "$repo/systeminformation/install.sh" "$build_dir/systeminformation"
}

# WaveOS's own Settings, in place of KDE's System Settings.
settings() {
    needs_design
    as_builder sh "$repo/settings/build.sh"
    sh "$repo/settings/install.sh" "$build_dir/settings"
}

# WaveOS's own shell: the menu bar.
shell() {
    needs_design
    as_builder sh "$repo/shell/build.sh"
    sh "$repo/shell/install.sh" "$build_dir/shell"
}

# What an account sees the first time it logs in.
setup() {
    needs_design
    as_builder sh "$repo/setup/build.sh"
    sh "$repo/setup/install.sh" "$build_dir/setup"
}

# The Dock is the shell's; this takes away the one before it.
dock() {
    sh "$repo/dock/install.sh"
}

# The desktop's scripts, the tooltip, and the wallpaper.
desktop() {
    sh "$repo/desktop/install.sh"
    sh "$repo/desktop/wallpaper/install.sh"
    sh "$repo/gtk/install.sh"
}

# Second desktop on another monitor (prototype): same account, assigned keyboard and mouse.
screens() {
    as_builder sh "$repo/screens/build.sh"
    sh "$repo/screens/install.sh" "$build_dir/screens"
}

# Colours, the two themes, and everything that is not WaveOS removed. Last: it renames the
# global themes to carry the layout the stages above installed.
system() {
    # First, on a machine that had MOS (WaveOS's name until 0.0.7): what MOS put in
    # place under its old names, which the stages above have put in place again under
    # WaveOS's, goes; and each account's settings move across.
    sh "$repo/system/forget-mos/install.sh"
    # What WaveOS does not use goes before the rest is put in place.
    sh "$repo/system/debloat/install.sh"
    sh "$repo/system/hidden-apps/install.sh"
    sh "$repo/system/password-dots/install.sh"
    sh "$repo/system/icons/install.sh"
    sh "$repo/system/fixed-look/install.sh"
    sh "$repo/system/first-login/install.sh"
    sh "$repo/system/crash-reports/install.sh"
    sh "$repo/system/own-key/install.sh"
    sh "$repo/system/start-disk/install.sh" || true
    sh "$repo/system/boot-splash/install.sh"
    sh "$repo/updater/install.sh"
}

[ "$(id -u)" -eq 0 ] || { echo "run as root" >&2; exit 1; }
# Before anything else, and so also before an updater from up to 0.9.87, which looks at none of
# this, could put the release before back: only root may change the releases that are kept. What
# cannot be made so is not gone back to; that is no reason to stop here.
if [ -d /var/lib/waveos/bundles ]; then
    sh "$repo/updater/waveos-own-releases" /var/lib/waveos/bundles "$(dirname "$repo")" || true
fi
# The packages such an updater took from the release before, for one compiled here.
if [ -z "$prebuilt" ] && [ "$builder" = root ] && [ -d "$build_dir" ]; then
    sh "$repo/updater/waveos-own-releases" --built "$build_dir"
fi
for stage in ${*:-$STAGES}; do
    case " $STAGES " in
        *" $stage "*) ;;
        *) echo "no such stage: $stage (stages: $STAGES)" >&2; exit 1 ;;
    esac
    echo "== $stage"
    "$stage"
done
echo "== done. Each account gets its desktop at its next login; apply.sh does it at once."
