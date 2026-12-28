#!/bin/bash
# Run over SSH against an unlocked local VirtualBox test seat. Unlock manually
# afterwards. An injected key can wake the guest if its virtual RTC stalls.
set -euo pipefail
[[ $(systemd-detect-virt) == oracle ]] || { echo 'VirtualBox only' >&2; exit 2; }
session=$(loginctl show-seat seat0 -p ActiveSession --value)
[[ -n $session && $(loginctl show-session "$session" -p User --value) == "$UID" ]]
[[ $(loginctl show-session "$session" -p Type --value) == wayland ]]
locked() { [[ $(loginctl show-session "$session" -p LockedHint --value) == yes ]]; }
if locked || [[ -n $(cat /sys/class/rtc/rtc0/wakealarm) ]]; then
    echo 'Need an unlocked seat and an unused RTC alarm' >&2
    exit 2
fi
sudo -n true
loginctl lock-session "$session"
for attempt in {1..40}; do
    if locked; then break; fi
    sleep 0.25
done
locked || { echo 'Lock was not confirmed' >&2; exit 1; }
start=$(date +%s)
sudo -n rtcwake -m no -s 15
trap 'sudo -n rtcwake -m disable' EXIT
sudo -n systemctl suspend
for attempt in {1..60}; do
    events=$(sudo -n journalctl -k --since "@$start" --no-pager | grep 'PM: suspend' || true)
    if [[ $events == *"suspend entry"*"suspend exit"* ]]; then
        echo "$events"
        locked || { echo 'Session did not remain locked' >&2; exit 1; }
        echo "Session $session remained locked through suspend and resume"
        exit 0
    fi
    sleep 1
done
echo 'Suspend or resume unconfirmed' >&2
exit 1
