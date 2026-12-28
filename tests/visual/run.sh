#!/bin/bash
# Takes the screenshots every release must still look like, in the VM, and compares them
# with the references (compare.py, scenes.json). Run from Git Bash on the host, with the VM
# running WaveOS as installed for the release (scripts/release.sh runs it):
#
#   tests/visual/run.sh            take the scenes and compare them
#   tests/visual/run.sh --accept   take them and make them the references
#
# If the VM is at its login screen it logs in, with the password in WAVEOS_VM_PASSWORD.
# The VM's clock is put back to 9:41 on 25 November 2026 before every scene, so the
# bar's time and the calendar read the same in every run, however long the run takes,
# and the clock is given back after.
# The pictures, and a page showing what differs, go to %TEMP%/waveos-visual.
set -u
here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../.." && pwd)
out=$(cygpath -u "$TEMP")/waveos-visual
VM_NAME=${WAVEOS_VM_NAME:-WaveOS-Dev}
VM_USER=${WAVEOS_VM_USER:-waveos}
VM_PORT=${WAVEOS_VM_PORT:-2222}
VM_KEY=${WAVEOS_SSH_KEY:-$HOME/.ssh/waveos_vm}
VM_KNOWN_HOSTS=${WAVEOS_SSH_KNOWN_HOSTS:-$HOME/.ssh/known_hosts_waveos}
vm() { powershell.exe -NoProfile -File "$(cygpath -w "$repo/scripts/vm.ps1")" -Vm "$VM_NAME" -User "$VM_USER" -Port "$VM_PORT" -Key "$(cygpath -w "$VM_KEY")" -KnownHosts "$(cygpath -w "$VM_KNOWN_HOSTS")" "$@"; }
# Each command to the VM is given two minutes: a VM that stops answering (VirtualBox
# starved by the host) fails the run instead of holding it for ever.
ssh_vm() { timeout 120 ssh -i "$VM_KEY" -p "$VM_PORT" -o UserKnownHostsFile="$VM_KNOWN_HOSTS" -o BatchMode=yes -o ConnectTimeout=15 -o ServerAliveInterval=10 -o ServerAliveCountMax=3 "$VM_USER@127.0.0.1" "$@"; }
# A command in the desktop session, with the session's own environment.
in_session() {
    ssh_vm "set -a; eval \"\$(tr '\\0' '\\n' < /proc/\$(pgrep -x plasmashell | head -n 1)/environ | grep -E '^[A-Z_][A-Z0-9_]*=' | sed \"s/'/'\\\\\\\\''/g; s/=\\(.*\\)/='\\1'/\")\"; set +a; $*"
}
shell_up() { ssh_vm 'pgrep -x waveos-shell > /dev/null' 2> /dev/null; }
# The clock is put back just before each scene, so that a scene taken a little later than
# the others still reads 9:41, and the bar redraws it before the picture is taken.
pin_clock() { ssh_vm 'sudo date -s "2026-11-25 09:41:00" > /dev/null'; sleep 1; }
shot() {
    pin_clock
    vm shot > /dev/null
    cp "$(cygpath -u "$TEMP")/waveos-shot.png" "$out/$1.png"
    echo "took $1"
}
# Back to the bare desktop: menus and panels closed, the apps the scenes opened quit.
bare() {
    vm keys esc > /dev/null
    vm keys esc > /dev/null
    ssh_vm 'pkill -x waveos-settings; pkill -x waveos-music; pkill -f "^(/usr/bin/)?waveos-diskutility"; true' 2> /dev/null
    # A click on the bare wallpaper, so that the next click is the first after it.
    vm click 720x600 > /dev/null
    vm move 720x450 > /dev/null
    sleep 1
    # An app just quit stays in the Dock among those opened last.
    ssh_vm 'kwriteconfig6 --file waveosdockrc --group General --key recents ""' 2> /dev/null
    sleep 1
}

rm -rf "$out"
mkdir -p "$out"

# Logged in is a desktop session on the screen (seat0), with the shell running in it: a
# shell alone can be one the account's service manager started for an ssh login, with no
# desktop at all, which is gone again as soon as that login ends.
desktop_up() { ssh_vm "loginctl list-sessions --no-legend | awk '\$3 == \"$VM_USER\" && \$4 == \"seat0\"' | grep -q . && pgrep -x plasmashell > /dev/null && pgrep -x waveos-shell > /dev/null" 2> /dev/null; }
if ! desktop_up; then
    [ -n "${WAVEOS_VM_PASSWORD:-}" ] || { echo "the VM is not logged in, and WAVEOS_VM_PASSWORD is not set" >&2; exit 2; }
    # Just after a restart the login screen takes a while to come up and take keys: it is
    # waited for, given a few seconds more, and the password typed again should the first
    # try not take.
    for _ in $(seq 1 60); do ssh_vm 'pgrep -f "^/usr/bin/sddm-greeter" > /dev/null' 2> /dev/null && break; sleep 2; done
    sleep 8
    for try in 1 2 3; do
        vm click 720x845 > /dev/null
        sleep 1
        vm type "$WAVEOS_VM_PASSWORD
" > /dev/null
        for _ in $(seq 1 24); do desktop_up && break; sleep 5; done
        desktop_up && break
        echo "not logged in yet (try $try)" >&2
    done
    desktop_up || { echo "the desktop did not start" >&2; exit 2; }
fi

# Every window closed: those open at the last logout come back at the login.
close_windows() {
    in_session 'f=$(mktemp --suffix=.js); echo "for (const w of workspace.windowList()) { if (w.normalWindow && w.closeable && w.resourceClass !== \"waveos-shell\" && w.resourceClass !== \"plasmashell\") w.closeWindow(); }" > $f
        n=waveos-close-windows; qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript $f $n; qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.start; sleep 2
        qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript $n; rm -f $f' > /dev/null
}
# Those coming back have a moment to.
sleep 5
close_windows

# The clock held, and the look the references were taken in: light, with nothing open.
# VirtualBox's guest service sets the clock back to the host's every few seconds; it
# is stopped while the scenes are taken. The pointer is moved first: the clock never jumps
# under a desktop nobody has touched for a while.
vm move 700x450 > /dev/null; vm move 720x450 > /dev/null
ssh_vm 'sudo systemctl stop vboxadd-service 2> /dev/null || true; sudo timedatectl set-ntp false && sudo date -s "2026-11-25 09:41:00" > /dev/null'
# The system menu's badge is the Store's count of the updates pending in the archive,
# which the machine's own updates change from one day to the next; seven is put in place
# for the scenes, which were taken with seven, and the machine's own count given back
# after. Discover's tray icon beside the clock comes and goes with those updates too, and
# the scenes were taken without it, so its notifier is stopped for them as well.
updates_file='$HOME/.cache/waveos/store-updates'
old_updates=$(ssh_vm "cat $updates_file 2> /dev/null" || true)
# The references show a full battery on the power adapter. VirtualBox gives the VM the host's
# battery only at times; when it has none, the kernel's own test battery stands in for it. It
# stays until the VM restarts: taken out, it reads as a battery at 0%, and the session warns
# that it is about to sleep.
if ! ssh_vm 'grep -qx Battery /sys/class/power_supply/*/type'; then
    ssh_vm 'sudo modprobe test_power battery_status=full battery_capacity=100 ac_online=on' \
        || echo "no battery in the VM, and the test one did not load" >&2
fi
old_recents=$(ssh_vm 'kreadconfig6 --file waveosdockrc --group General --key recents' 2> /dev/null || true)
# Search suggests the apps started from it last, and the Dock's while there are none: the
# list is put aside for the scenes. The shell has it in its memory, and is started afresh for
# them below, and again when it is given back.
searched='$HOME/.config/waveos/search.conf'
ssh_vm "[ ! -f $searched ] || { [ -f $searched.kept ] || cp -p $searched $searched.kept; sed -i '/^recent=/d' $searched; }"
# A WaveOS theme preference overrides the Plasma palette. Exercise both,
# and put the original file back even when screenshot collection fails.
prefs_backup=$(ssh_vm 'mktemp -d "$HOME/.config/waveos-visual.XXXXXXXX"') || exit 2
[[ $prefs_backup =~ ^/home/[a-zA-Z0-9._-]+/\.config/waveos-visual\.[a-zA-Z0-9]+$ ]] || exit 2
set_mode() {
    ssh_vm "python3 - '$prefs_backup' '$1'" <<'PY'
import json, os, sys
from pathlib import Path
backup = Path(sys.argv[1])
prefs = Path.home() / ".config/WaveOS/prefs.json"
original = backup / "original"
absent = backup / "absent"
if sys.argv[2] == "restore":
    if original.exists():
        original.replace(prefs)
    elif absent.exists():
        prefs.unlink(missing_ok=True)
        absent.unlink()
    (backup / "new").unlink(missing_ok=True)
    backup.rmdir()
else:
    if prefs.is_symlink():
        raise SystemExit("Refusing to replace linked preferences")
    data = json.loads(prefs.read_text()) if prefs.exists() else {}
    data["themeMode"] = sys.argv[2]
    prefs.parent.mkdir(exist_ok=True)
    if not original.exists() and not absent.exists():
        if prefs.exists():
            os.link(prefs, original)
        else:
            absent.touch()
    staged = backup / "new"
    staged.touch(mode=0o600)
    staged.write_text(json.dumps(data))
    staged.replace(prefs)
PY
}
restore() {
    set_mode restore || echo "Could not restore preferences from $prefs_backup" >&2
    ssh_vm "[ ! -f $searched.kept ] || mv $searched.kept $searched" 2> /dev/null
    in_session 'pkill -x waveos-shell; true' 2> /dev/null
    ssh_vm "kwriteconfig6 --file waveosdockrc --group General --key recents '$old_recents'" 2> /dev/null
    vm move 700x450 > /dev/null; vm move 720x450 > /dev/null
    ssh_vm "sudo timedatectl set-ntp true; sudo systemctl start vboxadd-service" 2> /dev/null
    # Put the clock back to the host's at once; without guest additions there is no
    # vboxadd-service to do it, and the next suite must not think the pinned hour is now.
    ssh_vm "sudo date -u -s '@$(date -u +%s)' > /dev/null" 2> /dev/null || true
    in_session "systemctl --user start 'app-org.kde.discover.notifier@autostart.service'" 2> /dev/null || true
    if [ -n "$old_updates" ]; then
        ssh_vm "printf '%s\n' '$old_updates' > $updates_file" 2> /dev/null
    else
        ssh_vm "rm -f $updates_file" 2> /dev/null
    fi
}
trap restore EXIT
set_mode light || exit 2
ssh_vm "mkdir -p ~/.cache/waveos; printf '7\n' > $updates_file"
in_session "systemctl --user stop 'app-org.kde.discover.notifier@autostart.service'" 2> /dev/null || true
in_session 'plasma-apply-lookandfeel -a org.kde.breeze.desktop > /dev/null 2>&1; true'
# The shell started afresh, so that nothing of before is left open in it.
in_session 'pkill -x waveos-shell; sleep 6' 2> /dev/null
for _ in $(seq 1 20); do shell_up && break; sleep 2; done
shell_up || { echo "the shell did not start again after it was stopped" >&2; exit 2; }
sleep 4
# Notification Center's list emptied, which the shell keeps from one start to the next.
in_session 'gdbus call --session --dest org.freedesktop.Notifications --object-path /org/freedesktop/Notifications --method org.waveos.Notifications.ClearAll > /dev/null 2>&1; true'
ssh_vm 'sudo date -s "2026-11-25 09:41:00" > /dev/null'
sleep 2
bare

shot desktop

# The Dock magnified under the pointer, with the name of the icon it is on.
vm move 602x858 > /dev/null; sleep 0.3; vm move 602x860 > /dev/null; sleep 1; shot dock; bare

vm click 27x14 > /dev/null; sleep 1.5; shot system-menu; bare
vm click 1266x14 > /dev/null; sleep 3; shot control-center; bare
vm click 1008x14 > /dev/null; sleep 1.5; shot wifi-menu; bare
vm click 1084x14 > /dev/null; sleep 1.5; shot battery-menu; bare
vm click 1360x14 > /dev/null; sleep 2.5; shot notification-center; bare

in_session 'qdbus6 org.waveos.Shell /Shell toggleSearch' > /dev/null; sleep 1.5; shot search; bare
# The collapsed bar with its four round buttons, which come out once the pointer is over it.
in_session 'qdbus6 org.waveos.Shell /Shell toggleSearch' > /dev/null; sleep 1.5; vm move 700x217 > /dev/null; sleep 1.5; shot search-buttons; bare
in_session 'qdbus6 org.waveos.Shell /Shell toggleApps' > /dev/null; sleep 1.5; shot search-apps; bare

# Settings' first start after the computer has started takes longer than the others.
in_session 'systemd-run --user --collect -q waveos-settings' > /dev/null; sleep 12; shot settings
# The same window in Overview, and minimized: a picture of it before the Trash.
vm keys f3 > /dev/null; sleep 2; shot overview; vm keys f3 > /dev/null; sleep 1
vm keys ctrl+m > /dev/null; sleep 2; shot dock-minimized; bare

# What the power button asks, which has no seconds counting down in it.
in_session 'qdbus6 org.kde.LogoutPrompt /LogoutPrompt org.kde.LogoutPrompt.promptAll' > /dev/null; sleep 2; shot power; bare

# Two apps whose sidebars are laid out as their own, light here and dark below.
app() { in_session "systemd-run --user --collect -q $1" > /dev/null; sleep 6; shot "$2"; bare; }
app '--setenv=WAVEOS_MUSIC_PAGE=albums waveos-music' music
app waveos-diskutility diskutility

set_mode dark || exit 2
# The dark wallpaper can take a while to come after a restart of the computer.
in_session 'plasma-apply-lookandfeel -a org.kde.breezedark.desktop > /dev/null 2>&1; systemctl --user restart plasma-plasmashell; sleep 15'
shot dark-desktop
app '--setenv=WAVEOS_MUSIC_PAGE=albums waveos-music' dark-music
app waveos-diskutility dark-diskutility
set_mode light || exit 2
in_session 'plasma-apply-lookandfeel -a org.kde.breeze.desktop > /dev/null 2>&1; systemctl --user restart plasma-plasmashell; sleep 6'

python "$(cygpath -w "$here/compare.py")" "$(cygpath -w "$out")" "$@"
