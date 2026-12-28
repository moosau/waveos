# App artwork taken from pearOS

The PNGs in this folder (and the vector sources in `svg/`) are the macOS-style app icons
from pearOS's `pearOS-blue` icon theme and its dock's Launchpad pictures. They are licensed
GPL-3.0 (launchpad: GPL-2.0-or-later) and are redistributed here under GPL-3.0-or-later as
part of WaveOS.

## Where each picture comes from

| WaveOS icon | pearOS source | Where it is in pearOS |
|---|---|---|
| `activitymonitor.png` | `org.gnome.SystemMonitor` | `pearOS-blue/apps/scalable/` |
| `apps-light.png`, `apps-dark.png` | `launchpad_light.png`, `launchpad_dark.png` | `pearos-dock` (`PearLauncher/contents/ui/icons/appicons/`) |
| `browser.png` | `safari` | `pearOS-blue/apps/scalable/` |
| `calculator.png` | `org.gnome.Calculator` | `pearOS-blue/apps/scalable/` |
| `calendar.png` | `org.gnome.Calendar` | `pearOS-blue/apps/scalable/` |
| `clock.png` | `org.gnome.Clocks` | `pearOS-blue/apps/scalable/` |
| `console.png` | `org.gnome.Console` | `pearOS-blue/apps/scalable/` |
| `contacts.png` | `org.gnome.Contacts` | `pearOS-blue/apps/scalable/` |
| `dictionary.png` | `org.gnome.Dictionary` | `pearOS-blue/apps/scalable/` |
| `diskutility.png` | `org.gnome.DiskUtility` | `pearOS-blue/apps/scalable/` |
| `files.png` | `file-manager` | `pearOS-blue/apps/scalable/` |
| `fontbook.png` | `org.gnome.Fonts` | `pearOS-blue/apps/scalable/` |
| `help.png` | `help-browser` | `pearOS-blue/apps/scalable/` |
| `imagecapture.png` | `org.gnome.Snapshot` | `pearOS-blue/apps/scalable/` |
| `music.png` | `org.gnome.Music` | `pearOS-blue/apps/scalable/` |
| `notes.png` | `org.gnome.Notes` | `pearOS-blue/apps/scalable/` |
| `passwords.png` | `org.gnome.PasswordSafe` | `pearOS-blue/apps/scalable/` |
| `photos.png` | `org.gnome.Photos` | `pearOS-blue/apps/scalable/` |
| `preview.png` | `org.gnome.Loupe` | `pearOS-blue/apps/scalable/` |
| `reminders.png` | `org.gnome.Todo` | `pearOS-blue/apps/scalable/` |
| `screenshot.png` | `org.gnome.Screenshot` | `pearOS-blue/apps/scalable/` |
| `settings.png` | `systemsettings` | `pearOS-blue/apps/scalable/` |
| `stickies.png` | `sticky` | `pearOS-blue/apps/scalable/` |
| `store.png` | `Appstore` (→ `software-center`) | `pearOS-blue/apps/scalable/` |
| `systeminformation.png` | `gnome-info` | `pearOS-blue/apps/scalable/` |
| `terminal.png` | `org.gnome.Terminal` | `pearOS-blue/apps/scalable/` |
| `textedit.png` | `org.gnome.TextEditor` | `pearOS-blue/apps/scalable/` |
| `videoplayer.png` | `org.gnome.Totem` | `pearOS-blue/apps/scalable/` |
| `voicememos.png` | `org.gnome.SoundRecorder` | `pearOS-blue/apps/scalable/` |
| `weather.png` | `org.gnome.Weather` | `pearOS-blue/apps/scalable/` |

## Sources and credit

- pearOS icons: <https://github.com/pearOS-archlinux/pearos-icons> (`pearOS-blue` theme,
  maintained by Alexandru Balan), GPL-3.0.
- pearOS dock Launchpad pictures: <https://github.com/pearOS-archlinux/pkgbuilds/tree/main/pearos-dock>
  (`pearos-dock`, GPL-2.0-or-later, a fork of WaveTask by Victor Calles; author Alexandru Balan).
- The pearOS theme is in turn built from the GPL-3.0 macOS-style icon themes
  [WhiteSur](https://github.com/vinceliuice/WhiteSur-icon-theme) and
  [MacTahoe](https://github.com/vinceliuice/MacTahoe-icon-theme) by Vince Liuice, and
  [Hatter](https://github.com/Mibea/Hatter) by Waarisbal, which draw on Adwaita.

The PNGs here are 512 x 512 renders of the SVGs, cropped to the tile so the picture fills
the square the shell expects; the SVGs in `svg/` are the original vector files. The
Launchpad pictures come only as PNGs from the dock repository. The pearOS icon theme uses
macOS-style app designs, which are lookalikes of Apple's icons; keep that in mind before
redistributing the build outside GPL terms.
