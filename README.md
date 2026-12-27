# WaveOS

A desktop operating system with a look, a shell and apps of its own. It is built on Ubuntu
26.04 and KDE Plasma's window manager; its programs are written in C++ and QML with Qt.

- [The desktop](#the-desktop)
- [The apps](#the-apps)
- [The system](#the-system)
- [Installing](#installing)
- [Updating](#updating)
- [Building](#building)
- [Testing and releasing](#testing-and-releasing)
- [Licence](#licence)
- [Where things are](#where-things-are)

## Screenshots
<img width="1280" height="800" alt="VirtualBox_TerraOS-Dev_27_12_2026_07_25_48" src="https://github.com/user-attachments/assets/85d770b3-4633-45a1-85f4-918faa831de9" />
<img width="1280" height="800" alt="VirtualBox_TerraOS-Dev_27_12_2026_08_16_50" src="https://github.com/user-attachments/assets/f14a8424-4dcc-4ddb-b364-cb8d6b11da6d" />
<img width="1280" height="800" alt="VirtualBox_TerraOS-Dev_27_12_2026_07_26_24" src="https://github.com/user-attachments/assets/3409bb29-f048-431c-b5c2-68f7075bc645" />
<img width="1280" height="800" alt="VirtualBox_TerraOS-Dev_27_12_2026_07_26_58" src="https://github.com/user-attachments/assets/dab97b8c-1896-42df-bede-1c9d7921f8e6" />
<img width="1280" height="800" alt="VirtualBox_TerraOS-Dev_27_12_2026_07_27_49" src="https://github.com/user-attachments/assets/4a80e8b3-6462-48aa-96cf-352b96fd5903" />
<img width="1280" height="800" alt="VirtualBox_TerraOS-Dev_27_12_2026_07_28_18" src="https://github.com/user-attachments/assets/1abfba88-31be-4217-a221-940d160e7035" />
<img width="1280" height="800" alt="VirtualBox_TerraOS-Dev_27_12_2026_07_28_52" src="https://github.com/user-attachments/assets/540df188-0ee0-4d0e-b540-34f8631c86f2" />
<img width="1280" height="800" alt="VirtualBox_TerraOS-Dev_27_12_2026_07_29_10" src="https://github.com/user-attachments/assets/d3ae97c9-af36-45cd-b14c-b1486dab7a1a" />

## The desktop

| Feature | What it does |
|---|---|
| Menu bar | The system's menu, the menus of the app in front, Wi-Fi, battery, status icons and the clock. Can hide itself |
| Dock | Kept, open and recent apps, minimized windows as pictures, folders that fan out or open as a grid, and the Trash. Bottom, left or right; magnifies under the pointer; can hide itself |
| Search | Finds and starts apps; finds files by name or by what they say, contacts, settings and what was copied; works out sums and conversions; does things such as Lock Screen. `Meta+Space` or `Alt+Space`, or typing on the bare desktop |
| Control Center | Wi-Fi, Bluetooth, sound, display, what is playing, dark mode, Focus and more, which can be added, removed, moved and resized |
| Notification Center | Notifications, each app's own settings for them, and widgets |
| Widgets | Clock, World Clock, Digital Clock, Calendar, Date, Batteries, Weather and Photos, on the desktop and in Notification Center |
| Overview | Every open window and every desktop at a glance. `F3` or `Ctrl+Up`; `Ctrl+Down` is App Windows, the front app's alone |
| Screenshots | The whole screen (`Meta+Shift+3`), a part or a window (`Meta+Shift+4`), or a bar with a timer and screen recording (`Meta+Shift+5` or `Print`) |
| Glass | The Dock, menus, Control Center, Search, sidebars and popups blur what is behind them and draw their tint, rim, bevel and shading with WaveOS's GPU Liquid Glass fragment shader |
| Light and dark | One look in two appearances, in every app, switched by hand, or at sunset and sunrise |
| Wallpaper and screen saver | Pictures and videos that come with WaveOS, and your own; a video plays on the lock screen and as the screen saver |

## The apps

WaveOS has 23 apps of its own:

| App | What it is for |
|---|---|
| **Activity Monitor** | What each process uses of the processor, memory, energy, disk and network, and quitting it |
| **Calculator** | Basic, Scientific and Programmer, unit and currency conversion, and a history |
| **Calendar** | Events by day, week, month and year; CalDAV accounts, subscriptions, import and export |
| **Clock** | World clock, alarms, stopwatch and timers |
| **Console** | The system's messages and crash reports |
| **Contacts** | Cards and groups; CardDAV accounts, import and export as vCard |
| **Dictionary** | Definitions, synonyms and Wikipedia articles, online |
| **Disk Utility** | Mounting, checking, erasing and partitioning disks, and opening disk images |
| **Files** | Icons, list, columns and gallery; tabs, tags, Quick Look, network servers and the Trash |
| **Font Book** | Seeing, installing, checking and grouping fonts |
| **Music** | A library of the music on the computer, by artist, album, song and genre, with playlists |
| **Notes** | Notes with styles, checklists, tables, pictures, links and tags, in folders |
| **Passwords** | Passwords, verification codes and Wi-Fi passwords, in the login keyring; warns of weak and reused ones |
| **Photos** | A library of pictures and videos, with albums, editing and slideshows |
| **Preview** | PDFs and pictures: reading, searching, marking up, signing, cropping and adjusting |
| **Reminders** | Lists with dates, repeats, flags and priorities; CalDAV accounts |
| **Settings** | Everything that can be changed about the computer and the account |
| **Stickies** | Coloured notes on the desktop |
| **Store** | Finding, installing, updating and removing apps, from Ubuntu's archive and the Snap Store |
| **System Information** | A report of the computer's hardware, network and software |
| **TextEdit** | Rich and plain text, with spelling, find, and export as PDF |
| **Voice Memos** | Recording, trimming and cleaning up the sound of recordings |
| **Weather** | The forecast here and in other cities, from Open-Meteo |

Other programs WaveOS gives its names and icons, and in some cases its look:

| App | The program |
|---|---|
| **Browser** | Firefox |
| **Terminal** | Konsole |
| **Video Player** | Haruna |
| **Archive Utility** | Ark |
| **Image Capture** | Skanpage |
| **Screen Sharing** | Remmina |

## The system

| Feature | What it does |
|---|---|
| Login and lock screen | One design for both, with each account's own wallpaper behind it |
| Setup | Greets an account at its first login: accessibility, Wi-Fi, time zone, light or dark |
| Start-up screen | WaveOS's mark in white on black, with a thin bar that fills as the computer starts |
| More than one display | Extend the desktop, mirror it, or give a second person a desktop of their own on the other display, with its own keyboard, pointer and pen |
| Updates | Looked for at start-up and daily, installed on request or overnight; a release that does not install whole is undone and the one before put back |
| Crash reports | Every crash is kept, and a report written of what went wrong, in `/var/log/waveos/reports`. Nothing is sent anywhere |
| Lean | GNOME's desktop, second copies of apps, KDE's games and Ubuntu's crash reporting are removed |

## Installing

**From a disc image.** Start the computer from it; the installer opens. To make an image, on a
machine that runs WaveOS:

```sh
sudo sh iso/build.sh        # leaves the image in /var/tmp/waveos-iso
```

**On Ubuntu 26.04 with KDE Plasma.** Turn on `deb-src` in apt's sources, then from a checkout of
this repository:

```sh
sudo sh install.sh          # builds and installs everything; most of an hour
sh apply.sh                 # sets up this account at once; others are at their next login
```

Log out and in again.

## Updating

In Settings, General, Software Update: Update Now, or Update Tonight. A machine reads releases
from the public repository. Where releases are kept in a private mirror, a machine needs its
own token that may read them; put it in `/etc/waveos/update-token`, readable by root only:

```sh
sudo install -Dm600 /dev/stdin /etc/waveos/update-token     # paste it, then Ctrl+D
```

By hand:

```sh
sudo /usr/libexec/waveos-update install <bundle>    # a release from a file, with no network
sudo /usr/libexec/waveos-update rollback            # back to the release before
```

Every release carries a manifest, `waveos-release.json`, listing the SHA-256 of its bundle
(`waveos-<version>-bundle.tar.zst`) and of its source archive
(`waveos-<version>-source.tar.gz`), and a detached signature of it,
`waveos-release.json.sig`. An update checks that signature against the release signing key
installed at `/usr/libexec/waveos-release-key.pem` (its public half is kept in this
repository at `updater/waveos-release-key.pem`), and checks whatever it downloads against
the manifest's SHA-256. A release with no valid signature, or a bundle or source that does
not match its signed manifest, is not installed; the machine keeps the release it has.

Installing from a file needs the signed manifest and its signature beside the bundle, in the
same folder: `waveos-release.json` and `waveos-release.json.sig`, with the bundle keeping
the name its manifest gives it.

## Building

`install.sh` takes the names of stages, to build and install only those:

```sh
sudo sh install.sh shell settings
```

A stage is an app's folder, or one of `dependencies`, `login`, `windows`, `widgets`, `design`,
`settings`, `shell`, `setup`, `dock`, `desktop`, `screens` and `system`. Development is done on
Windows against a VirtualBox machine that runs WaveOS: `scripts/vm.ps1` copies the repository
into it, runs commands there and takes screenshots.

## Liquid Glass shader kit and extra desktop tools

This tree also carries the WaveOS GPU Liquid Glass kit and a self-contained fallback
desktop, built from the top-level CMake project:

```sh
cmake -B build -G Ninja
cmake --build build
```

- `shared/design/shaders/liquid_glass.frag` and `GlassShaderFace.qml` draw every glass
  surface of `WaveOS.Design` on the GPU (squircle SDF, frosted blur, bevel refraction,
  chromatic dispersion, directional specular rim, inner shadow and hairline). The same
  fragment shader runs live in-window refraction when given a `backdropSource`.
- `packages/waveos-kit` (`WaveOS.Kit`) is the standalone GPU shader kit: `GlassSurface`
  (tiers `clear`, `floating`, `sidebar`, `control`, `solid`, with analytical SDF shadows
  and accessibility fallbacks), tokens and controls. It needs `qt6-shadertools-dev`.
- `packages/waveos-prefs` is the shared preference store (`~/.config/WaveOS/prefs.json`)
  that keeps theme, accent, reduced motion and reduced transparency in step across the
  design module, the shells, Settings and the appearance bridge (GTK apps included).
- `packages/waveos-fallback-shell` (`waveos-fallback-shell`) is a self-contained
  layer-shell desktop: Menu Bar, Dock, Control Center, Notification Center, Search,
  Overview, app launcher, dialogs and toasts. With `--wallpaper-only` it paints the
  Golden Gate desktop layer behind WaveOS Shell. `packaging/install-dev.sh` installs the
  session entry, KWin scripts and assets on a development machine.
- `apps/settings-compact` (`waveos-settings-compact`) is a compact settings front-end that
  edits the shared preferences live; `apps/gallery` (`waveos-gallery`) showcases and tunes
  the shader optics.
- `docs/design-system.md` describes the tokens, motion rules and GPU glass pipeline.

The extra tools need Qt 6.9+, Qt Shader Tools, KF6 Config/WindowSystem, LayerShellQt and
KWayland client libraries in addition to the build dependencies below.

## Testing and releasing

```sh
python scripts/design-check.py      # every app uses the design system's parts
python scripts/readme-check.py      # this page agrees with the code
sh scripts/tests.sh                 # what programs work out; needs Qt, so in the machine
tests/visual/run.sh                 # 19 screens, compared with their references
tests/use/run.sh                    # every app and the shell, used as a person uses them
python scripts/risk                 # what changed since the last release, by risk
python scripts/crashes <computer>   # what has gone wrong on a computer, each problem once
```

`scripts/release.sh` runs every check, builds the release, installs and restarts it, tests it,
and publishes it only if all of that went well and nothing of WaveOS's crashed.
[scripts/README.md](scripts/README.md) has the details.

## Licence

WaveOS is free software under the GNU General Public License, version 3 or later; see
[LICENSE](LICENSE). [NOTICE](NOTICE) lists the third-party works and their licences.
Some bundled assets keep their own licences: the Golden Gate wallpaper in
`packages/waveos-fallback-shell/assets/` is a separate CC BY-SA 3.0 asset, not GPL, and its
attribution and compatibility note are in `CREDITS.md` beside it.
WaveOS is an independent project, not affiliated with or endorsed by any other company or
project.

## Where things are

| Folder | What is in it |
|---|---|
| `activitymonitor` `store` `calculator` `calendar` `clock` `console` `contacts` `dictionary` `diskutility` `files` `fontbook` `music` `notes` `passwords` `photos` `preview` `reminders` `settings` `stickies` `systeminformation` `textedit` `voicememos` `weather` | The apps, a folder each |
| `shell` | Menu bar, Dock, Search, Control Center, notifications, widgets, wallpaper, screen saver, screenshots |
| `shared` | What several programs use; `shared/design` is the design system every app draws with |
| `login` | The login and lock screens |
| `setup` | The first login |
| `windows` | Window frames, glass, Overview, and Terminal's and Video Player's look |
| `widgets` | Patches to the menus, controls and alerts of other Qt programs |
| `gtk` | Browser's look, and window buttons for GTK apps |
| `desktop` | Keyboard shortcuts, layout, tooltip and wallpapers |
| `dock` | Clean-up of files the shell's Dock does not use |
| `screens` | The second person's desktop on another display |
| `system` | Colours, icons, start-up screen, crash reports, and what is removed from Ubuntu |
| `updater` | Finding, installing and undoing updates |
| `installer` `iso` | The installer, and the disc image it is on |
| `scripts` | Building, checking and releasing |
| `tests` | Tests of the whole desktop |
| `packages` | The GPU Liquid Glass shader kit (`WaveOS.Kit`), shared preferences and the fallback desktop shell |
| `apps` | The glass optics gallery and the compact settings front-end |
| `packaging` `docker` `docs` | Session and KWin packaging, development container, design notes |
| `.github` | The GitHub Actions release workflow |
