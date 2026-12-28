#!/bin/bash
# Makes a release of WaveOS, from Git Bash on the host, and refuses to if it does not pass:
#
#   WAVEOS_VM_PASSWORD=... WAVEOS_RELEASE_SIGNING_KEY=<release signing key outside the repo> \
#       scripts/release.sh <version> <release notes file> [--reviewed <file>]
#
#  1. checks what needs no VM, side by side: the apps against the design system, the README
#     against the code, and that every script can be read; and sorts what changed by risk
#     (scripts/risk), where high-risk changes need the file of their review (--reviewed);
#  2. sets VERSION, and commits it;
#  3. builds the release in the VM, ready-built, and installs it there
#     (scripts/release-build.sh);
#  4. restarts the VM into it, and checks it was installed whole (updater/waveos-health) and
#     what its programs work out (scripts/tests.sh), side by side;
#  5. runs the tests of the whole desktop, one at a time, since they share the screen, the
#     pointer and the clock: the screenshots every release must still look like
#     (tests/visual/run.sh), then every other tests/<name>/run.sh;
#  6. checks that nothing of WaveOS's crashed since the restart (scripts/boot-crashes.py);
#  7. only if all of that passed: pushes, tags, and publishes the release on GitHub with
#     its bundle, the source of the release commit, and a manifest of their SHA-256 that is
#     signed with the release key (WAVEOS_RELEASE_SIGNING_KEY), which machines check
#     before installing anything (updater/waveos-update).
#
# Stops at the first step that fails, with nothing published; the tests of 5 are all run, and
# 6 after them, so that one run says everything that is wrong. Nothing may be committed or
# edited in this folder meanwhile, new files included: it stops if anything was, and what it
# pushes and tags is the very commit it built (scripts/release-guard.sh).
set -euo pipefail
if ! command -v python >/dev/null; then
    python() { python3 "$@"; }
fi
version=${1:?the version, as 0.4.0}
notes=${2:?a file with the release notes}
[[ "$version" =~ ^[0-9]+(\.[0-9]+)*$ ]] || { echo "the version must be numbers separated by dots, as 0.4.0" >&2; exit 1; }
review=()
case "${3:-}" in
    "") ;;
    --reviewed) review=(--reviewed "${4:?the file of the review}") ;;
    *) echo "not an option: $3" >&2; exit 1 ;;
esac
here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/.." && pwd)
. "$here/release-guard.sh"
# Where the VM is and how to reach it; the same names are read by scripts/vm.ps1, crashes,
# tests/use/run.py and tests/visual/run.sh. The account's password is WAVEOS_VM_PASSWORD.
VM_NAME=${WAVEOS_VM_NAME:-WaveOS-Dev}
VM_USER=${WAVEOS_VM_USER:-waveos}
VM_PORT=${WAVEOS_VM_PORT:-2222}
VM_KEY=${WAVEOS_SSH_KEY:-$HOME/.ssh/waveos_vm}
VM_KNOWN_HOSTS=${WAVEOS_SSH_KNOWN_HOSTS:-$HOME/.ssh/known_hosts_waveos}
VM_HOME=${WAVEOS_VM_HOME:-/home/$VM_USER}
export WAVEOS_VM_NAME="$VM_NAME" WAVEOS_VM_USER="$VM_USER" WAVEOS_VM_PORT="$VM_PORT"
export WAVEOS_SSH_KEY="$VM_KEY" WAVEOS_SSH_KNOWN_HOSTS="$VM_KNOWN_HOSTS" WAVEOS_VM_HOME="$VM_HOME"
vbox="/c/Program Files/Oracle/VirtualBox/VBoxManage.exe"
vm() { powershell.exe -NoProfile -File "$(cygpath -w "$repo/scripts/vm.ps1")" -Vm "$VM_NAME" -User "$VM_USER" -Port "$VM_PORT" -Key "$(cygpath -w "$VM_KEY")" -KnownHosts "$(cygpath -w "$VM_KNOWN_HOSTS")" "$@"; }
ssh_vm() { timeout 900 ssh -o ServerAliveInterval=10 -o ServerAliveCountMax=3 -i "$VM_KEY" -p "$VM_PORT" -o UserKnownHostsFile="$VM_KNOWN_HOSTS" -o BatchMode=yes -o ConnectTimeout=10 "$VM_USER@127.0.0.1" "$@"; }
wait_ssh() { for _ in $(seq 1 60); do ssh_vm true 2> /dev/null && return 0; sleep 5; done; echo "the VM does not answer" >&2; return 1; }
step() { printf '\n== %s\n' "$*"; }
# Runs checks side by side, given as a name and a command each, and says how each went, with
# what a failed one said. Fails if any did.
together() {
    local said names=() pids=() i bad=0
    said=$(mktemp -d)
    while [ $# -gt 0 ]; do
        i=${#names[@]}
        names+=("$1")
        ( eval "$2" ) > "$said/$i" 2>&1 < /dev/null &
        pids+=($!)
        shift 2
    done
    for i in "${!names[@]}"; do
        if wait "${pids[$i]}"; then
            echo "passed: ${names[$i]}"
        else
            bad=1
            echo "FAILED: ${names[$i]}"
            sed 's/^/    /' "$said/$i"
        fi
    done
    rm -rf "$said"
    return "$bad"
}
# Every script of the repo can be read by what runs it.
scripts_read() {
    local file first python=() bad=0
    while IFS= read -r file; do
        [ -f "$file" ] || continue
        IFS= read -r first < "$file" || true
        case "$first" in
            '#!'*python*) python+=("$file") ;;
            '#!'*sh) bash -n "$file" || bad=1 ;;
        esac
    done < <(git grep -lI '^#!')
    python -c 'import ast, sys
for name in sys.argv[1:]: ast.parse(open(name, encoding="utf-8").read(), name)' "${python[@]}" || bad=1
    return "$bad"
}

cd "$repo"
[ -f "$notes" ] || { echo "no such file: $notes" >&2; exit 1; }
checked=$(git rev-parse HEAD)
guard_same "$checked" "commit or put away the changes first" || exit 1
[ "$(git branch --show-current)" = main ] || { echo "releases are made from main" >&2; exit 1; }
guard_signing_key || { echo "nothing was built or published" >&2; exit 1; }
# The tags of the releases before are made on GitHub, so they are fetched: this version may be
# there already, and what changed is counted from the last.
git fetch -q --tags origin
! git rev-parse -q --verify "refs/tags/v$version" > /dev/null || { echo "v$version exists already" >&2; exit 1; }

step "checks that need no VM"
together \
    "the apps against the design system" 'python "$here/design-check.py"' \
    "the README against the code" 'python "$here/readme-check.py"' \
    "every script can be read" scripts_read \
    "the release's own checks" 'python -X utf8 "$here/test_release.py"' \
    || { echo "nothing was built or published" >&2; exit 1; }

step "what changed, by risk"
python "$here/risk" ${review[@]+"${review[@]}"} || { echo "high-risk changes need a second agent's review and a summary for the user first (CLAUDE.md)" >&2; exit 1; }

step "VERSION $version"
guard_version "$version" "$checked" || exit 1

step "building the release in the VM"
"$vbox" showvminfo "$VM_NAME" --machinereadable | grep -q 'VMState="running"' || "$vbox" startvm "$VM_NAME" --type headless > /dev/null
wait_ssh
vm sync > /dev/null
guard_same "$release_commit" "while it was copied into the VM" || exit 1
# A log of this run's own: one left by a build that was stopped says that build went well,
# and was once taken for this one's. A build still going from before is stopped, and its
# bundle taken away, so that what is published can only be this build's.
log=/var/log/waveos-release-$version-$(date +%s).log
ssh_vm "sudo systemctl stop waveos-release-build.service 2> /dev/null; sudo rm -f /var/log/waveos-release-*.log /var/tmp/waveos-$version-bundle.tar.zst"
ssh_vm "sudo systemd-run --unit=waveos-release-build --collect -q --setenv=SUDO_USER=$VM_USER sh -c 'sh $VM_HOME/waveos-desktop/scripts/release-build.sh > $log 2>&1; echo rc=\$? >> $log'"
until ssh_vm "grep -q '^rc=' $log" 2> /dev/null; do
    # Gone without saying how it ended (the VM restarted, or it was stopped).
    ssh_vm "systemctl is-active -q waveos-release-build.service || grep -q '^rc=' $log" || { sleep 5; ssh_vm "grep -q '^rc=' $log" || { echo "the build stopped before it was done" >&2; exit 1; }; }
    sleep 15
done
ssh_vm "grep -E '^== |^bundle:' $log"
ssh_vm "grep -q '^rc=0\$' $log" || { ssh_vm "tail -n 40 $log"; echo "the build failed" >&2; exit 1; }

step "restarting the VM into it"
boot=$(ssh_vm 'cat /proc/sys/kernel/random/boot_id')
ssh_vm 'sudo systemctl reboot -i' || true
# A connection may still be answered while the machine shuts down, so the wait is for the
# new boot, which has another boot id, not just for the machine to answer.
now=""
for _ in $(seq 1 120); do
    sleep 5
    now=$(ssh_vm 'cat /proc/sys/kernel/random/boot_id' 2> /dev/null) || now=""
    if [ -n "$now" ] && [ "$now" != "$boot" ]; then break; fi
done
if [ -z "$now" ] || [ "$now" = "$boot" ]; then echo "the VM did not restart" >&2; exit 1; fi
wait_ssh
together \
    "installed whole" 'ssh_vm "sudo /usr/libexec/waveos-health /var/lib/waveos/bundles/$version/build"' \
    "native checks" 'ssh_vm "sh ~/waveos-desktop/tools/build/test-native.sh"' \
    "what the programs work out" 'ssh_vm "sh ~/waveos-desktop/scripts/tests.sh"' \
    || { echo "nothing was published" >&2; exit 1; }

failed=()
step "the screenshots"
"$repo/tests/visual/run.sh" || { failed+=("the screenshots differ from the references; see %TEMP%\\waveos-visual\\report.html"); }
for folder in "$repo"/tests/*/; do
    name=$(basename "$folder")
    [ "$name" != visual ] || continue
    if [ -f "$folder/run.sh" ]; then
        step "tests/$name"
        bash "$folder/run.sh" || failed+=("tests/$name failed")
    else
        echo "tests/$name has no run.sh: a tool, not run"
    fi
done

# By the id of this start of the VM, not by the time: the tests set the clock back.
step "what crashed since the restart"
ssh_vm "sudo python3 ~/waveos-desktop/scripts/boot-crashes.py $now" || failed+=("something crashed, or it could not be told; see above")
if [ ${#failed[@]} -gt 0 ]; then
    printf '%s\n' "${failed[@]}" "nothing was published" >&2
    exit 1
fi

step "publishing"
guard_same "$release_commit" "during the tests" || exit 1
bundle=$(cygpath -u "$TEMP")/waveos-$version-bundle.tar.zst
bundle_dir=$(dirname "$bundle")
scp -q -i "$VM_KEY" -P "$VM_PORT" -o UserKnownHostsFile="$VM_KNOWN_HOSTS" "$VM_USER@127.0.0.1:/var/tmp/waveos-$version-bundle.tar.zst" "$bundle"
guard_publish "$release_commit" "$version" "$notes" "$bundle" || {
    rm -f "$bundle" "$bundle_dir/waveos-$version-source.tar.gz" "$bundle_dir/waveos-release.json" "$bundle_dir/waveos-release.json.sig"
    exit 1
}
rm -f "$bundle" "$bundle_dir/waveos-$version-source.tar.gz" "$bundle_dir/waveos-release.json" "$bundle_dir/waveos-release.json.sig"
echo "released: $(gh release view "v$version" --json url -q .url)"
