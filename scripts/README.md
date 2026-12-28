# Scripts

| Script | What it does |
|---|---|
| `release.sh` | Makes a release, and publishes nothing unless every check passes (below) |
| `release-guard.sh` | Holds a release to the commit it built, for `release.sh` |
| `test_release.py` | Tests `release.sh`, `boot-crashes.py` and `risk`, in a repository thrown away, without the VM |
| `test_ownership.py` | Tests that root never runs a release another account could change; `test_release.py` runs it, as it does every `test_*.py` |
| `test_layout.py` | Checks the app registry, compatibility paths, installation stages and manifest handling |
| `test_image.py` | Tests what keeps private things out of the disc image, on made-up copies of a system |
| `release-build.sh` | Builds a release in the VM, ready-built, for `release.sh` |
| `design-check.py` | Fails when an app draws its own copy of a part of `framework/design` |
| `readme-check.py` | Fails when the README does not agree with the code |
| `tests.sh` | Runs component tests under `tests/tst_*.qml`; needs Qt, so in the VM |
| `boot-crashes.py` | Says which programs of WaveOS's crashed since the VM started |
| `risk` | Sorts what changed by how much harm a mistake in it could do |
| `crashes` | Prints each problem in a computer's crash reports once, and whether it is new |
| `vm.ps1` | Copies the repository into the VM, runs commands, clicks, types and takes screenshots there |
| `fake-hardware.py` | Gives the VM a trackpad, tablet, gamepad, printer, scanner and Bluetooth device, to test Settings with |
| `greeter-test.sh` | Shows the login screen from the checkout, inside a running session |
| `build-patched.sh` `install-patched.sh` `deb-build.sh` `cmake-fresh.sh` `wait-dpkg.sh` | Steps of building and installing that several folders use |

## Making a release

```sh
WAVEOS_VM_PASSWORD=... scripts/release.sh <version> <notes file> [--reviewed <file>]
```

Nothing may be committed, edited or added in the folder meanwhile, by anyone: the release stops
if anything was. What is pushed and tagged is the very commit that was built. The notes and the
review are kept outside the repository.

1. On this computer, side by side: `design-check.py`, `readme-check.py`, `test_release.py`, and
   that every script can be read. `risk` prints what changed; high-risk changes need `--reviewed`.
2. In the VM: the release is built, installed, and the VM restarted into it.
3. `waveos-health` and `tests.sh`, side by side; then every `tests/<name>/run.sh`, one at a
   time, since they share the screen, the pointer and the clock.
4. `boot-crashes.py`: nothing of WaveOS's may have crashed since the restart, nor what keeps
   the passwords, Terminal, or another program in a part of WaveOS's that it loads.
5. Only then is it pushed, tagged and published.

A test is found by where it is: `<folder>/tests/tst_<name>.qml` for what a program works out,
`tests/<name>/run.sh` for the whole desktop. A folder in `tests` with no `run.sh` is a tool,
and is named as one that was not run.

A review is a text file:

```
Reviewed: <the commit it was read up to>

## Summary
<what changed and what could go wrong, for the user, in plain English>
```

It holds while nothing high-risk has changed after that commit.

## Releasing from GitHub Actions

`.github/workflows/release.yml` runs the same `scripts/release.sh` from a manual workflow
dispatch (`Release` → *Run workflow*) with the version, release notes and review summary as
inputs. The pipeline builds and tests inside the WaveOS VirtualBox VM, so it targets a
self-hosted Windows runner labelled `waveos-release` with Git Bash, Python, OpenSSL, `gh`,
VirtualBox and the release VM already set up. Add repository secrets
`WAVEOS_RELEASE_SIGNING_KEY` (PEM contents of the signing key, kept outside the repo) and
`WAVEOS_VM_PASSWORD`; VM name, port, user and SSH paths can be overridden with repository
variables if they differ from the defaults in the workflow.

## Rules for Ubuntu's packages

- A patched package is built with `build-patched.sh` and installed with `install-patched.sh`,
  which installs every package of that source and holds them. Installing only the changed one
  can make apt remove Plasma.
- Held, it gets no security updates of Ubuntu's but those a release of WaveOS is built with, so
  as few are patched as can be. A change that Ubuntu's version has by now is left out by itself,
  and the build says so; then the package goes: out of `install.sh`, which has to give each
  machine Ubuntu's own back (`apt-mark unhold`, and `apt-get install` of its packages at
  Ubuntu's version), in the same release.
- Build dependencies are installed with `--no-remove`.
- A file that belongs to a package is never overwritten: it is diverted (`dpkg-divert`) or
  excluded (`system/fixed-look/dpkg-exclude.cfg`), so upgrades neither undo WaveOS nor collide
  with it.
- A setting is fixed for the whole system by marking that one key in `system/fixed-look/xdg/`,
  not its group.
