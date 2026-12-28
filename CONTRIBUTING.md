# Contributing to WaveOS

Thank you for helping. Changes of every size are welcome: fixes, new behaviour, tests,
documentation and translations.

## Getting set up

Development is done in a virtual machine running WaveOS: `scripts/vm.ps1` copies the
repository into it, runs commands there and takes screenshots, and `sudo sh install.sh <stage>`
builds and installs one part. `scripts/README.md` explains building, testing and releasing;
`README.md` says what everything is and where it lives.

Keep the virtual machine headless and run GUI tools offscreen (`QT_QPA_PLATFORM=offscreen`):
the screen belongs to whoever is using it.

## Making a change

- One change per commit, with a message that says what changed and why in plain English.
- Read the code around you first and match its style. Comments are plain English and say
  why; only keep comments that explain something useful.
- Design: use what `framework/design` provides; an app does not draw a shared part again. If a
  shared part is wrong, fix it there once. `python scripts/design-check.py` must pass.
- User-facing text uses WaveOS's own names and never names another company, its products or
  its systems. `CLAUDE.md` has the table of names and the rule; `python scripts/readme-check.py`
  checks the README against the code and its wording rules.
- Change the README in the same commit as what it describes, and check every claim against
  the code.
- Add a test where it will be found by itself: `<folder>/tests/tst_*.qml` for what a program
  works out, or `tests/<name>/run.sh` for the whole desktop.
- Before sending a change, run what you can on your machine:
  `python scripts/design-check.py`, `python scripts/readme-check.py`,
  `python scripts/test_release.py`, and the tests for what you touched.

Changes that touch anything run as root, the login screens, the installer, the updater or
anything that writes or deletes a person's files deserve extra care: explain what could go
wrong and how it was tested. `python scripts/risk` sorts changes by risk.

## Reporting bugs

Open an issue at <https://github.com/moosau/waveos/issues> with what you did, what
you expected, what happened, and the WaveOS version. For a security problem, follow
`SECURITY.md` instead.

## Licence

Contributions are accepted under the GNU General Public License, version 3 or later
(`LICENSE`), the same licence as WaveOS. Third-party works and their licences are listed in
`NOTICE`.
