#!/bin/sh
# Retire payloads from older direct installations. Never touch user profiles.
set -eu
for app in Calendar Contacts Reminders Notes Stickies Dictionary TextEdit; do
    id=$(printf '%s' "$app" | tr '[:upper:]' '[:lower:]')
    rm -f "/usr/bin/waveos-$id" "/usr/share/applications/org.waveos.$app.desktop"
done
rm -f /usr/bin/waveos-calendar-agent /etc/xdg/autostart/waveos-calendar-agent.desktop \
      /etc/xdg/autostart/waveos-stickies-login.desktop
alarms=/etc/xdg/autostart/org.gnome.Evolution-alarm-notify.desktop
if [ "$(dpkg-divert --truename "$alarms")" = "$alarms.waveos-disabled" ]; then
    dpkg-divert --quiet --local --rename --divert "$alarms.waveos-disabled" --remove "$alarms"
fi
for name in org.kde.merkuro.calendar org.kde.korganizer org.kde.merkuro.contact org.kde.kaddressbook org.gnome.Contacts org.kde.knotes org.gnome.Notes; do
    entry="/usr/local/share/applications/$name.desktop"
    [ -f "$entry" ] || continue
    if grep -Eq '^Exec=waveos-(calendar|contacts|reminders|notes|stickies|dictionary|textedit)( |$)' "$entry"; then
        rm -f "$entry"
    fi
done
if ! command -v calamares >/dev/null; then
    for dir in /usr/share/applications /usr/local/share/applications; do
        for name in kubuntu-calamares waveos-installer calamares; do
            entry="$dir/$name.desktop"
            if [ -f "$entry" ] && grep -qx 'Name=Install WaveOS' "$entry"; then
                rm -f "$entry"
            fi
        done
    done
    rm -f /etc/xdg/autostart/waveos-live.desktop /usr/libexec/waveos-start-installer
fi
for dir in /usr/share/applications /usr/local/share/applications; do
    update-desktop-database --quiet "$dir" 2>/dev/null || true
done
