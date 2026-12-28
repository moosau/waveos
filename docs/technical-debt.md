# Desktop engineering review

The [registry](../core/components.tsv) covers 16 production apps. The [architecture guide](architecture.md) describes build and verification commands.

## Implemented safeguards

- Files and Preview separate window lifecycle from navigation, preferences and editing. Their QML views receive typed controllers and explicit signals. The [installed accessibility test](../tools/build/test-accessibility.py) exercises renaming, switching views and tabs, opening Pictures, selecting PDF pages, navigating a contact sheet, activating a bookmark, checking the accessible match count and stepping through search results. [Control tests](../tests/design/Controls.qml) check mirrored sidebar triggers, keyboard activation, reduced motion and text contrast in both themes.

- The production shell and all registered apps use [WaveOS.Design](../framework/design/README.md). Window geometry, sidebar controls, motion, keyboard focus and accent presets have shared implementations. [Design checks](../scripts/design-check.py) catch common copies and literal transition timings.
- The private Settings stress test repeatedly switches between Appearance, Desktop & Dock and Default Apps. Menu setup now uses direct signal handlers to avoid a crash in Qt while constructing a loaded pane. The [capture tests](../scripts/test_captures.py) cover missing manifest entries, blank captures and reused frames.
- [PasswordModel](../apps/passwords/src/PasswordModel.cpp) serializes blocking authentication, vault, network and CSV work on a worker thread. A lock invalidates pending results and requests cancellation. Loss of the Secret Service owner also locks the model. [Native tests](../tests/unit/passwords.cpp) exercise a private keyring, CSV operations, locking during a request, dismissed and early prompt completions, provider replacement, cancelled exports and verification codes.
- Both launchers use [DesktopEntry.h](../framework/DesktopEntry.h). [Launcher tests](../tests/unit/launcher.cpp) cover localized names, visibility and precedence. The shell separates [search result handling](../desktop/shell/qml/SearchResults.js) and [grid placement](../desktop/shell/qml/ControlGrid.js) from presentation.
- Debian packaging and the installed desktop refresh share staging. [Refresh tests](../scripts/test_refresh.py) cover file modes, unsafe paths, backup sync failure, continued recovery if one restore fails, process termination, storage exhaustion while writing the manifest, package takeover, edited files and corrupt backups. See [recovery instructions](architecture.md).

## Golden Gate design review

The reference is the [512 Pixels screenshot gallery](https://512pixels.net/projects/aqua-screenshot-library/macos-27-golden-gate/). The visual target covers existing WaveOS apps. Search keeps its current layout. The reference images belong outside the build.

| Area | Implemented | Further validation or missing capability |
|---|---|---|
| Files | Flush sidebar with shared frame, cutout and blur corners, compact and wide toolbars, four view buttons, shared selection, folder tint, separate home icon sizing, standard media folders | AT-SPI checked long mixed Arabic and Latin names at 125% with reversed layout. Moving a window between physical displays still needs testing. |
| Preview | Page thumbnails, outlines, contact sheet, bookmarks, results grouped by page, rank or page ordering, page and match counts, annotation and document controls | Orca announced the document and Find control. The PDF test saves twice, preserves a form field and a link and checks rendering with Poppler. Complex forms and handwriting still need broader samples. |
| Appearance | Increase Contrast with opaque surfaces, Light, Dark, Auto, glass preview, text highlight, folder colors, Dock and widget style | Tint covers WaveOS surfaces. Third-party app internals and icon artwork may differ. |
| Desktop and Dock | Plate, adaptive icon sizing, widget visibility and style, first-run layout | Checked long lists on all three edges in a two-output KWin session. Widget bounds now reserve the visible plate. Hardware hotplug remains untested. |
| Control Center | Shared layout rules for placement, resizing and editing, keyboard-adjustable sliders and a capability-aware initial layout | Unsupported continuity actions use local alternatives. Test real brightness, output changes and Bluetooth devices. |
| Menu bar | Four visibility modes, Bluetooth, Sound and Display shortcuts | Real device changes need hardware tests. |
| Focus | Manual duration and daily intervals use [one scheduling rule](../framework/FocusSchedule.h) in Settings and the shell. | Covered daylight saving gaps and repeated hours, two independent D-Bus clients, cookie ownership and disconnect. Check actual resume and system clock changes. |
| System information | About panel and Settings read common Linux system facts | The panel can be dragged within the screen. Double click resets its position. |
| Services | Existing account, network, privacy, sound and power panes use local system services | Apple services, Stage Manager and Apple-specific hardware settings have no direct WaveOS implementation. |

## Verification on TerraOS-Dev

The original desktop received 19 packages. All 49 files matched the package manifest. The first run passed 49 of 50 interactions. The Dock test took a capture before the minimized thumbnail settled. It now waits for a stable thumbnail and verifies restoration. The complete rerun passed 50 of 50, then all ten Files, Preview and Dock follow-ups passed after the menu changes. No programs died. Spotlight was left unchanged. The local report is in `artifacts/verified-1228/index.html`.

The VM passed 128 release checks, 23 interaction harness checks, 312 QML assertions, six design runs, five native suites, 60 Settings pane requests and the accessibility checks at default scale, 125% and mirrored 125%. Orca initially missed speech events under load. The longer run with a flushed log recorded both the Files rename field and Preview search. The accessible search result controls also passed direct AT-SPI checks. Increase Contrast updates running apps through the shared design service. The tested foreground and background combinations reach 7:1 with it on.

The visual review pairs the available references with 16 app windows, 25 matching Settings pages and shell views. It also compares the 23 other Settings pages across themes. The private display sessions use temporary homes. Their hardware and account states differ from the installed desktop.

| Check | Scope |
|---|---|
| `sudo sh tools/build/test-full-disk.sh` | Exhausts an isolated 1 MiB tmpfs during the second file replacement and compares both restored originals. |
| `bash tools/build/test-displays.sh /tmp/display-check` | Creates two virtual KWin outputs at 100% and 125%, checks notification inhibition and saves Dock captures for inspection. Only the primary output has the shell. |
| `bash tools/build/test-orca.sh` | Inspects Orca speech events on Wayland for Files rename and Preview search using synthetic data. |
| `python3 tools/build/test-accessibility.py --scaled --rtl` | Exercises Files and Preview through the accessibility bus and keyboard. Omit either or both flags to vary the test. |
| `sudo bash tools/build/test-crash-recovery.sh` | Replays an isolated dirty ext4 journal after interrupting a two-file update and checks both original files after rollback. |
| `bash tools/build/test-wallet.sh build/unit/passwords` | Completes the KDE Wallet 6 creation prompt in a throwaway account. The native suite also exercises GNOME Keyring. |
| `bash tools/build/test-image.sh path/to/WaveOS.iso` | Checks the digest, BIOS and UEFI entries, kernel, initrd, package inventory and a disposable signing key. Rejects a modified checksum. |
| [Image inputs](../distribution/iso/inputs.sh) | The [build guide](architecture.md) describes the optional lock and epoch. The image tests reject changed inputs. |

[DestinationSheet](../apps/files/qml/DestinationSheet.qml) owns the Go to Folder and Connect to Server interactions. Folder suggestions come from the local directory model and support arrow keys and Return. Use Browse for network discovery. Favorites persist only on explicit addition and accept simple server addresses without user credentials or query strings. A test favorite survived reopening Files and was removed. No external server was contacted for this test.

Notification Center now preserves widgets outside its panel. Long launcher lists reserve space for magnification. The desktop grid uses the actual Dock width on the left or right and its height at the bottom.

The upgraded account has hidden MIME handlers for plain text in Nano and video in ffplay, plus Music for MPEG and FLAC. No extra app grid entries are needed. Passwords checks cancellation while waiting for authentication and between CSV chunks or rows. Export uses atomic replacement. The design service reads valid appearance overrides independently. The KDE motion setting wins over stale JSON. A malformed preferences file is protected from replacement.

## Image and session verification

The VM built the Calamares disk module and the live filesystem. After updating the Files and Preview binaries, the sanitized tree passed the privacy scan again. Two assemblies from the same prepared disc tree yielded identical ISO bytes. The checksum passed test signing and verification. The release key was never used. This tests the final assembly stage. Rebuilding independently from a frozen package snapshot is a separate check.

TerraOS-Dev booted the verified ISO through UEFI with the original drive disconnected. Calamares completed an installation to the sole blank 48 GiB virtual disk and ejected the ISO. The installed system booted from disk. The new user signed in and completed Setup. Neither the launcher nor Files → Applications displayed Install WaveOS. The original disk and EFI settings were restored afterwards. The original account signed in again, the shell service was active and all 49 files matched the extracted packages after reboot. The disposable disk was removed.

The [suspend test](../tools/build/test-vm-suspend.sh) recorded kernel s2idle entry and exit 12 seconds apart. The desktop stayed locked on resume. Unlocking at the console cleared the lock hint and returned to the desktop.

Files and Preview menus request window actions through signals. Their Help items open shortcut sheets. Private display tests cover the shell on the primary display, and playback through the VM audio device completed without changing volume or mute.

## Remaining limits

- An ext4 journal replay does not simulate losing power during account, policy or package database changes. The direct refresh restores files only.
- Test Wi-Fi credentials, Bluetooth devices, physical monitor hotplug, panel brightness, audio quality and sleep on hardware. The VM has virtual Ethernet and audio. Orca speech events do not measure intelligibility.
- Check broader translated workflows with native speakers. The RTL fixture tests layout and multilingual paths. Increase Contrast checks cover selected states. A blocked filesystem call can still delay worker shutdown.
- The screenshots compare corresponding layouts. Icon artwork, widget content, fonts, hardware and available services differ. Proprietary services and apps absent from WaveOS are outside this comparison.
