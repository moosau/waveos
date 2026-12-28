# Screens

How the displays are used: one desktop across all of them (extend), the same picture on
each (mirror), or a separate desktop on another monitor, for a second person, in the same
account: its own pointer, its own keyboard, its own pen, its own windows. The laptop's
screen keeps the built-in keyboard and touchpad; the monitor takes the keyboard, mouse
and pen tablet it is given.

KWin has one pointer and one keyboard focus for a whole session, and this does not change
that. The separate desktop is a second window manager, running as one full-screen window
of the first, with the dock and the menu bar started inside it.

## How it works

| File | What it does |
|---|---|
| `waveos-screens` | The control: lists screens and devices, keeps the mode and which keyboard, pointer and pen are the separate desktop's (`~/.config/waveos/screens.conf`), starts and stops it, and (`watch`, at login) puts a display that is plugged in to the chosen use |
| `waveos-screens-session` | The separate desktop while it is up: a nested `kwin_wayland` on a message bus of its own, `plasmashell` and `waveos-shell` inside it |
| `seat/` | A KWin plugin, active only in that nested KWin: it reads the assigned devices with libinput, as the main desktop reads its own, so a pen keeps its pressure and tilt |
| `input/waveos-screens-input.c` | Opens and grabs (`EVIOCGRAB`) an assigned device and hands it to that plugin, so the main desktop stops hearing it. Where the plugin cannot run (a KWin it was not built for) it plays the devices into the desktop through KWin's fake-input protocol instead, without pen pressure |
| `waveos-screens-systemd` | Stands in for the account's systemd on the separate desktop's message bus, for the scopes snaps (Firefox) need before they start |
| `waveos-screens-launch` | Starts an app on the separate desktop rather than handing it to a copy on the main one; browsers get a profile of their own |
| `place.js` | Run in the main desktop: puts that window on its screen, full-screen, out of the task switcher, and keeps the main pointer and windows off that screen. Unplugging the screen puts it away, with what is open on it |

`waveos-screens-input` is installed setgid `input`, which is what lets it open keyboards
and mice; it gives the group up as soon as one is open. The account is not put in the
`input` group, where everything it runs could read every key.

## Use

Settings → Displays, or:

```
waveos-screens displays                       # what is connected, and how it is used
waveos-screens mode separate                  # or extend, or mirror
waveos-screens devices                        # the keyboards, pointers and pens, each with its id
waveos-screens assign keyboard by-id/usb-413c_Dell_KB216_Wired_Keyboard-event-kbd
waveos-screens assign pen by-id/usb-UGTABLET_6_inch_PenTablet_000000-if01-event-mouse
waveos-screens status                         # pressure=yes when the pen is read with its pressure
```

A device is remembered by the name the system keeps for it from one start to the next
(`by-id`, or `by-path` where it has none), so it is still the separate desktop's after a
restart. Unplugged, it is let go; plugged back in, it is taken again. An assignment made
while the separate desktop is up takes effect at once.

## Install

```
sudo sh install.sh screens settings
```

## Limits

- A window cannot be moved from one screen to the other.
- Two devices of the same make and model, with no serial number of their own, are told
  apart by the socket each is in, so swapping their sockets swaps them.
- Sound is one output, shared.
- Turning the separate screen off closes what was open on it, unsaved work included;
  Settings asks first.
- The plugin is built for the KWin installed when WaveOS was; after a KWin update the pen
  has no pressure on the separate screen until WaveOS is updated, which builds it again.
