#!/bin/sh
# Gives the picture shown while the system starts and shuts down WaveOS's own:
# black, WaveOS's mark in white, and under it a thin bar that fills as the computer
# starts; the same picture, at the same sizes, as the session splash shown after logging
# in. Not a computer maker's logo, nor another system's, on any machine. The
# pictures are drawn by build.py; waveos.script places them, in Plymouth's script plugin,
# which Plymouth itself carries.
# Run as root. Needs python3-pil.
set -eu
here=$(cd "$(dirname "$0")" && pwd)

themes=/usr/share/plymouth/themes
theme=$themes/waveos
# Above the priority of any theme a package installs.
PRIORITY=200

rm -rf "$theme"
python3 "$here/build.py" "$theme"
install -m644 "$here/waveos.script" "$theme/waveos.script"
cat > "$theme/waveos.plymouth" << THEME
[Plymouth Theme]
Name=WaveOS
Description=The mark of WaveOS on black, with a bar that fills as the computer starts
ModuleName=script

[script]
ImageDir=$theme
ScriptFile=$theme/waveos.script
THEME

update-alternatives --install "$themes/default.plymouth" default.plymouth "$theme/waveos.plymouth" "$PRIORITY" > /dev/null
update-alternatives --set default.plymouth "$theme/waveos.plymouth" > /dev/null
# The picture is shown from the first moments of starting, out of the image the system
# starts from; that is made again with it inside.
update-initramfs -u

# Plymouth only starts when the kernel is told "splash"; without it the screen stays
# black, or shows the kernel's text, until the login screen. A drop-in adds "quiet splash"
# to whatever the machine already passes (a machine's own fixes stay as they are). In the
# moment between the picture going and the login screen coming, the console is bare:
# systemd's "[ OK ] Finished ..." lines and the text cursor would show there, so both are
# kept off it. Failures still go to the journal.
install -d /etc/default/grub.d
cat > /etc/default/grub.d/50-waveos-splash.cfg << 'EOF'
# Written by WaveOS (system/boot-splash): show the start-up picture, not the kernel's text.
for word in quiet splash loglevel=3 systemd.show_status=false rd.systemd.show_status=false vt.global_cursor_default=0; do
    case " $GRUB_CMDLINE_LINUX_DEFAULT " in
        *" $word "*) ;;
        *) GRUB_CMDLINE_LINUX_DEFAULT="${GRUB_CMDLINE_LINUX_DEFAULT:+$GRUB_CMDLINE_LINUX_DEFAULT }$word" ;;
    esac
done
# The picture is drawn on the screen the firmware set up until the graphics card's own
# driver loads, seconds later. A UEFI machine hands Linux that screen; on an older (BIOS)
# one the boot loader goes back to text first, and the picture has nowhere to be drawn,
# so the text version shows instead. Kept in graphics, it is drawn from the start.
GRUB_GFXPAYLOAD_LINUX=keep
EOF
# The picture goes with a plain "plymouth quit", which blanks the screen for the moment
# the login screen takes to draw. 0.0.3 kept its last frame on screen instead
# ("plymouth quit --retain-splash", as GDM does), and that stops the computer starting:
# the kept picture holds the first virtual terminal, so SDDM starts its display on the
# second, and the switch to it never finishes (X waits in VT_WAITACTIVE for ever, the
# spinner's last frame stays, there is no login screen; seen on an Acer Aspire A315-54,
# 2026-11-15). GDM can keep the picture because it draws on the same terminal; SDDM here
# does not. So the override 0.0.3 wrote is taken away again.
rm -f /etc/systemd/system/plymouth-quit.service.d/50-waveos-retain-splash.conf
# As the picture goes, Plymouth has systemd write its "[ OK ] Finished ..." lines again,
# whatever the kernel was told, and they stood on the bare console until the login screen
# came. Signal 21 of its own (systemd(1), SIGRTMIN+21) stops them, before the picture goes
# and before systemd says that it has gone; and what was written is wiped off once the
# picture has gone. Not before: until then Plymouth holds the console, and a program that
# writes to it waits for ever, and the computer with it (seen in a VM, 2026-12-22).
install -d /etc/systemd/system/plymouth-quit.service.d
cat > /etc/systemd/system/plymouth-quit.service.d/50-waveos-quiet.conf << 'EOF'
# Written by WaveOS (system/boot-splash).
[Service]
ExecStartPre=-/usr/bin/kill --signal RTMIN+21 1
ExecStartPost=-/usr/bin/kill --signal RTMIN+21 1
ExecStartPost=-/usr/bin/timeout 1 /bin/sh -c "printf '\\033[2J\\033[H' > /dev/tty1"
# Whatever goes wrong here, the login screen is not kept waiting.
TimeoutStartSec=20
EOF
systemctl daemon-reload

if command -v update-grub > /dev/null; then
    update-grub 2> /dev/null
fi
