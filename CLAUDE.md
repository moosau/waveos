# WaveOS

A desktop operating system on Ubuntu 26.04 and KDE's KWin, with a shell, login screen and apps
of its own in C++ and QML. The README says what it has and where everything is; it is right,
because `scripts/readme-check.py` holds it to the code.

## Where to look

- An app: its folder. `qml/Look.qml` has its layout's measures, `src/` what it does, and
  `build.sh` and `install.sh` are what the top `install.sh` runs for it as a stage.
- What every app draws with: `framework/design` (read its README). Colours outside QML:
  `system/colors/build.py`. The shell's measures: `desktop/shell/qml/Look.qml` and `Dock.qml`. Window
  frames: `framework/window/look.h`. Login and lock screen: `system/login/interface/theme.conf`.
  Controls of other Qt programs: `distribution/patches/breeze`.
- Building, testing and releasing: `scripts/README.md`.

## Start here when something is wrong

Read the crash reports first, before guessing: `python scripts/crashes <user@computer>` (or
`vm`, or a saved report). It prints each problem once and says which are new. Reports are the
user's: they stay on their computers, never in this repository or anywhere online.

## Working

- **The virtual machine** (VirtualBox) is where it is built and seen. `scripts/vm.ps1 sync`
  copies the repository into it; there, `sudo sh install.sh <stage>` builds and installs a
  part. Use one virtual machine at a time. `scripts/vm.ps1`, `scripts/release.sh`,
  `scripts/crashes`, `tests/use/run.py` and `tests/visual/run.sh` take the VM's name, account,
  SSH key, known-hosts file, port and home folder from `WAVEOS_VM_NAME`, `WAVEOS_VM_USER`,
  `WAVEOS_SSH_KEY`, `WAVEOS_SSH_KNOWN_HOSTS`, `WAVEOS_VM_PORT` and `WAVEOS_VM_HOME`; their
  defaults are a VM named `WaveOS-Dev` with the account `waveos`. The account's password for
  the tests is taken from `WAVEOS_VM_PASSWORD` and is never written down.
- **The screen belongs to whoever is using it.** Never open a window, a browser or a console
  on a screen in use, or take the focus. Start the VM headless; render offscreen
  (`QT_QPA_PLATFORM=offscreen`).
- **Tests that set the VM's clock** (`tests/visual/run.sh` does) are never run without moving
  the pointer in the VM first. For the same reason, compare nothing in the VM by the time of
  day: use the boot id.
- **Design.** What `framework/design` has, no app draws again. If a shared part is wrong, mend it
  there, once. `python scripts/design-check.py` must pass.
- **Comments** are plain English and say why. Match the file you are in.

## Risk

`python scripts/risk` sorts what changed since the last release (`--worktree` counts what is
not committed).

- **Low**: colours, spacing, words, pictures. The automatic checks are enough.
- **Middle**: what an app does, otherwise. Read the difference, and try what it changes.
- **High**: `system/login/`, `system/updater/`, `distribution/installer/`, `distribution/iso/`, `system/`, `compositor/`, anything run as
  root, anything that writes or deletes the user's files or passwords. Before a release, a
  second person, who did not write it, reviews it, and a summary in plain English of what
  changed and what could go wrong is written for the user. Both go in one file (its form is in
  `scripts/README.md`), given to `release.sh` with `--reviewed`. When in doubt, it is high.

## Releasing

`scripts/release.sh <version> <notes file> [--reviewed <file>]` runs every check and publishes
only if all pass. Never go around a failed check. A new test goes where it is found by
itself: `<folder>/tests/tst_*.qml`, or `tests/<name>/run.sh`.

## Names people read

In anything a person reads (menus, windows, settings, notifications, the installer, release
notes, documents), use WaveOS's own names, and never name another company, its products or
its systems, nor compare WaveOS with them.

| Use | For |
|---|---|
| Files | the file manager |
| Browser | the web browser |
| Store | the app store |
| Search | finding apps, files, settings and answers from the keyboard |
| Overview | every open window and every desktop at a glance |
| App Windows | the front app's windows alone |
| Video Player | the video player |
| Apps | the grid of every app |
| Liquid Wave | the glass material |
| Wave | the wallpaper that comes with WaveOS |

Plain words stay: Dock, Control Center, Notification Center, Notes, Preview, Settings and so on.
What WaveOS has no counterpart for is said in a plain word, or left out.

Identifiers carry the same names: `org.waveos.Files`, `waveos-store`, the folders `files` and
`store`, the QML types `FilesWindow`, `LiquidWave`, `Search`, the D-Bus names, settings' keys,
shortcut ids and files such as `distribution/gtk/firefox/browser.css`. Keep them in step with what they name.

## The README

It says what WaveOS is today: no versions, dates, history or plans. Change it in the same
commit as what it describes, and check each claim against the code. `readme-check.py` checks
the apps, the test screens, the folders and the words; the rest is up to you.
