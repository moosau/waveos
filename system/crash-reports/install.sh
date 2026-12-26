#!/bin/sh
# Stops the system under WaveOS from collecting a report each time a program crashes and
# asking, in its own name and its own window, whether to send it to its makers. They
# are not WaveOS's makers, and the question came up over the desktop at any moment. Run as
# root.
set -eu

# What collects the reports, and what sends them.
if [ -f /etc/default/apport ]; then
    sed -i 's/^enabled=.*/enabled=0/' /etc/default/apport
fi
for unit in apport.service apport-forward.socket apport-autoreport.path apport-autoreport.timer whoopsie.service whoopsie.path; do
    if systemctl list-unit-files "$unit" > /dev/null 2>&1; then
        systemctl disable --now "$unit" > /dev/null 2>&1 || true
    fi
done
# The reports already collected, which would still be asked about.
rm -f /var/crash/*.crash /var/crash/*.upload /var/crash/*.uploaded

# In their place, WaveOS's own: every crash kept by systemd-coredump (installed with
# WaveOS's other needs), the log kept across restarts, and waveos-report writing down what
# went wrong where it can be read later (/var/log/waveos/reports/latest.txt). Nothing of
# it leaves the computer.
here=$(cd "$(dirname "$0")" && pwd)
install -Dm644 "$here/coredump.conf" /etc/systemd/coredump.conf.d/50-waveos.conf
install -Dm644 "$here/journald.conf" /etc/systemd/journald.conf.d/50-waveos.conf
install -d -m 2755 -g systemd-journal /var/log/journal
install -Dm755 "$here/waveos-report" /usr/libexec/waveos-report
install -Dm644 -t /usr/lib/systemd/system "$here/waveos-report.service" "$here/waveos-report.timer" "$here/waveos-report.path"
systemctl daemon-reload
systemctl restart systemd-journald 2> /dev/null || true
systemctl enable --now waveos-report.timer waveos-report.path > /dev/null 2>&1 || true
