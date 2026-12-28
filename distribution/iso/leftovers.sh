#!/bin/sh
# Looks in the copy of a system that is to go on a disc for what belongs to the machine it was
# copied from, or to its owner. Run as root, by iso/build.sh:
#
#   leftovers.sh <copy> <WaveOS's source> [<account taken out of the copy>...]
#
# Says where something is, a line each, and never what: what is in the files is not to be shown,
# nor to go in a log. Its last line is "looked everywhere"; without that line, or when it fails,
# it has not looked, and what it did say is not all.
set -eu
copy=$1
source=$2
shift 2
accounts=$*

lost() {
    echo "could not look: $*" >&2
    exit 1
}
[ -d "$source" ] || lost "there is no $source"
cd "$copy" || lost "in $copy"

# find and grep, that end all of this when they fail. Finding nothing is no failure, which grep
# says with a 1 and a real one with a 2. The folders and files given that are not there are
# left out first, for either fails over one.
look() { find "$@" || lost "find $*"; }
hold() {
    status=0
    grep "$@" || status=$?
    [ "$status" -le 1 ] || lost "grep $*"
}
there() {
    for path; do
        [ ! -e "$path" ] && [ ! -L "$path" ] || printf '%s\n' "$path"
    done
}
owned() { chroot "$copy" dpkg -S "/$1" > /dev/null 2>&1; }
# Of what is given a line each, what no package brought.
unowned() {
    printf '%s\n' "$1" | while IFS= read -r path; do
        [ -z "$path" ] || owned "$path" || printf '%s\n' "$path"
    done
}

# Without these it is no copy of a system, and finding nothing in it would say nothing.
for file in etc/passwd etc/shadow etc/group etc/gshadow etc/sudoers var/lib/dpkg/status; do
    [ -s "$file" ] && [ -r "$file" ] || lost "$copy/$file"
done

# The accounts.
awk -F: '$3 >= 1000 && $3 < 60000 {print "etc/passwd: an account that logs in"}' etc/passwd || lost etc/passwd
awk -F: '$2 == "" || $2 ~ /\$/ {print "etc/shadow: an account with a password, or with none asked"}' etc/shadow || lost etc/shadow
there etc/passwd- etc/shadow- etc/group- etc/gshadow- etc/subuid- etc/subgid-
# Their names, only where names of accounts are written: one may be a plain word.
for account in $accounts; do
    # shellcheck disable=SC2046
    hold -rlwF -e "$account" $(there etc/passwd etc/group etc/shadow etc/gshadow etc/subuid etc/subgid \
        etc/sudoers etc/sudoers.d etc/cloud/cloud.cfg.d var/lib/cloud var/lib/sddm/state.conf \
        etc/sddm.conf etc/sddm.conf.d etc/cups/subscriptions.conf)
done

# What belongs to an account's number: the first account of a new computer gets the first one
# again, and would have it. A thousand names tell as much as all of them.
others=$(look $(there etc usr opt root boot srv var home) -uid +999 -uid -60000)
printf '%s\n' "$others" | awk 'NF && NR <= 1000'

# What lets someone be root without being asked.
# shellcheck disable=SC2046
hold -rlE '^[^#]*NOPASSWD' $(there etc/sudoers etc/sudoers.d)
if [ -d etc/sudoers.d ]; then
    rules=$(look etc/sudoers.d -type f)
    unowned "$rules"
fi

# The list of what sudo asks for, as its package brought it.
package=$(chroot "$copy" dpkg -S /etc/sudoers) || lost "what brought etc/sudoers"
as_brought=$(chroot "$copy" dpkg-query -W -f='${Conffiles}\n' "${package%%:*}") || lost "etc/sudoers as it was brought"
as_brought=$(printf '%s\n' "$as_brought" | awk '$1 == "/etc/sudoers" {print $2}')
now=$(md5sum < etc/sudoers) || lost etc/sudoers
[ "$as_brought" = "${now%% *}" ] || echo etc/sudoers
# And what the desktop lets someone do without being asked: what no package brought is
# WaveOS's own, word for word.
for folder in $(there etc/polkit-1 usr/share/polkit-1/rules.d usr/local/share/polkit-1); do
    rules=$(look "$folder" -type f)
    rules=$(unowned "$rules")
    for rule in $rules; do
        ours=
        # The SDDM rule moved below system/login in the component tree.
        if [ "$rule" = etc/polkit-1/rules.d/50-waveos-face.rules ] &&
           cmp -s "$rule" "$source/system/login/sddm/50-waveos-face.rules"; then
            ours=1
        fi
        for file in "$source"/*/"${rule##*/}" "$source"/*/*/"${rule##*/}"; do
            ! cmp -s "$rule" "$file" || ours=1
        done
        [ -n "$ours" ] || printf '%s\n' "$rule"
    done
done

# Folders that are to be empty.
for folder in home root/.ssh root/.cache var/crash var/lib/systemd/coredump var/lib/cloud \
    var/lib/bluetooth var/lib/fprint var/lib/fwupd/pki \
    var/lib/shim-signed/mok var/lib/snapd/device/private-keys-v1 \
    var/lib/AccountsService/users var/lib/waveos-login/wallpapers var/lib/systemd/linger \
    var/spool/cron/crontabs etc/NetworkManager/system-connections var/lib/NetworkManager \
    var/lib/snapd/snapshots var/cache/waveos etc/cups/ppd etc/cups/ssl etc/apt/auth.conf.d \
    var/lib/ubuntu-advantage/private var/backups srv etc/wireguard; do
    [ ! -d "$folder" ] || look "$folder" -mindepth 1 ! -type d ! -path home/.directory
done

# The accounts' pictures, as the login screen has them. The two there are always are sddm's.
if [ -d usr/share/sddm/faces ]; then
    faces=$(look usr/share/sddm/faces ! -type d)
    unowned "$faces"
fi

# Networks, their passwords and the keys of private ones, which Ubuntu keeps here as well: a plan
# may say that NetworkManager looks after them all, and nothing else.
if [ -d etc/netplan ]; then
    for plan in $(look etc/netplan -type f); do
        hold -lvE '^[[:space:]]*(#.*)?$|^network:[[:space:]]*$|^[[:space:]]+version:[[:space:]]*2[[:space:]]*$|^[[:space:]]+renderer:[[:space:]]*NetworkManager[[:space:]]*$' "$plan"
    done
fi

# Files that are not to be there; the machine's number may be, with nothing in it.
there etc/ssh/ssh_host_* etc/waveos/update-token var/lib/plocate/plocate.db \
    var/lib/systemd/random-seed var/lib/systemd/credential.secret \
    etc/cups/printers.conf* etc/cups/classes.conf* etc/apt/auth.conf \
    etc/ubuntu-advantage/machine-token* var/lib/ubuntu-advantage/machine-token* \
    etc/sddm.conf.d/95-waveos-autologin.conf
[ ! -s etc/machine-id ] || echo etc/machine-id
[ ! -s var/lib/dbus/machine-id ] || echo var/lib/dbus/machine-id

# Who this machine is to the store snaps come from, and who is signed in to it.
if [ -e var/lib/snapd/state.json ]; then
    python3 - var/lib/snapd/state.json << 'EOF' || lost var/lib/snapd/state.json
import json, sys
with open(sys.argv[1]) as file:
    auth = json.load(file)["data"].get("auth") or {}
if auth.get("users") or auth.get("macaroon-key") or any((auth.get("device") or {}).get(name) for name in ("serial", "key-id", "session-macaroon")):
    print(sys.argv[1])
EOF
fi
# Its name to storage reached over the network; the line that has one made may be there.
if [ -e etc/iscsi/initiatorname.iscsi ]; then
    hold -l '^[[:space:]]*InitiatorName=' etc/iscsi/initiatorname.iscsi
fi
# Answers given to packages that name one of its disks.
if [ -e var/cache/debconf/config.dat ]; then
    hold -lE '^Value: .*/dev/' var/cache/debconf/config.dat
fi
# What the login screen shows, the message written for it among that: as WaveOS brings it.
if [ -e etc/sddm/login.conf ]; then
    status=0
    cmp -s etc/sddm/login.conf "$source/system/login/sddm/login.conf" || status=$?
    case "$status" in 0) ;; 1) echo etc/sddm/login.conf ;; *) lost etc/sddm/login.conf ;; esac
fi

# And, wherever they are: keys that let someone in, saved passwords, what was typed in a
# shell, and reports of crashes. /usr is packages' own but for /usr/local.
# shellcheck disable=SC2046
look $(there etc var root opt srv usr/local) -type f \( -name authorized_keys -o -name 'id_rsa*' \
    -o -name 'id_ed25519*' -o -name 'id_ecdsa*' -o -name '*.kwl' -o -name '*.keyring' -o -name '.*_history' \
    -o -name .lesshst -o -name 'core.*.zst' -o -name '*.crash' \)

# Keys, whatever they are called, by how they begin. Those a package brought are known to all.
# shellcheck disable=SC2046
keys=$(hold -rlIE -e '-----BEGIN ([A-Za-z0-9]+ )*(PRIVATE KEY|Static key)' $(there etc var root opt srv home usr/local))
unowned "$keys"

echo "looked everywhere"
