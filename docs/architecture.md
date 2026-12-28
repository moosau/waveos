# WaveOS architecture

## Which build should I use?

| Goal | Command on a prepared Linux builder | Result |
|---|---|---|
| Compile the production desktop | `cmake --preset desktop && cmake --build --preset desktop` | Independent builds under `build/desktop/components` |
| Compile one app and the design runtime | `cmake --build --preset desktop --target waveos-files` | Files and its design dependency |
| Compile the standalone environment | `cmake --preset standalone && cmake --build --preset standalone` | Gallery, compact settings, kit, preferences and fallback shell |
| List install stages | `sh install.sh --list-stages` | Ordered IDs without modifying the system |
| Install one component on a development machine | `sudo sh install.sh files` | System installation, including the design dependency |
| Build a local package for inspection | `sh distribution/debian/build.sh build/desktop/components artifacts/debs design files` | Debian payload packages for the matching WaveOS base |

The original unqualified CMake configuration still selects the standalone environment. Development scripts that expect a particular output directory can use `cmake -S . -B build`. The desktop build requires the Ubuntu dependencies listed in [install.sh](../install.sh). Build targets do not run privileged installers. Upstream package rebuilds, system policy, account migration and image assembly are separate operations. Use the production installer for a complete system.

The component builds share [a CMake contract](../framework/application.cmake) and a [build helper](../tools/build/component.sh). Each app retains a local project so it can build alone and Qt can register its types separately. The desktop preset schedules one component at a time. Set `WAVEOS_JOBS` to bound parallel compilers inside ordinary components. The install and release scripts retain their existing build directory layout.

## Ownership and dependencies

- **Core** owns [session startup](../core/session) and the [app registry](../core/components.tsv). Each line contains an ID and relative source directory separated by a tab. The order is the installation order. Register each production app once and use the same ID for its folder, build directory and waveos-prefixed binary.
- **Framework** supplies WaveOS.Design, common window code, symbols, appearance, hardware adapters and account controls. [ShellSettings.qml](../framework/design/ShellSettings.qml) keeps shared clock defaults, notification preview settings and the shell preference filename consistent. Settings writes the existing KConfig keys. The shell observes the file. Other keys retain their existing adapters.
- **Apps** contain per-application models, views and integration instructions. Keep business logic and blocking work out of the GUI thread. A registered app needs CMakeLists.txt, build.sh, install.sh, a launcher, a documented behavior contract and an entry in the app table.
- **Desktop** owns the shell, wallpaper integration and Plasma layout. KWin remains independent. Plasma starts [the user service](../core/session/plasma/waveos-shell.service), which runs [the keeper](../core/session/plasma/waveos-shell-keeper). The main process shares one Qt event loop across its windows. Client menu requests use asynchronous replies. Changing windows invalidates earlier requests. Search combines provider results in [SearchResults.js](../desktop/shell/qml/SearchResults.js).
- **Compositor** contains the KWin effects, decoration and integrations. **System** owns login, onboarding, additional seats, icons, diagnostics, updates and system defaults.
- **Distribution** owns downstream patches, GTK integration, Debian payload assembly, live media and Calamares integration. **Experiments** contains the separately built standalone session. Its development launcher has a different process lifetime and preference store.
- **Tools** holds reusable build and verification commands. **Scripts** remains the stable interface for release automation, VM access, checks and patched upstream builds.

## Desktop scope

The registry now contains 16 applications. Calendar, Contacts, Reminders, Stickies, Notes, Dictionary and TextEdit have been retired. The shell keeps its calendar and date widgets. Search no longer indexes contacts or creates documents in removed apps. [Upgrade cleanup](../system/debloat/retire.sh) removes direct-install payloads and stale installer entries, preserves home directories and restores the upstream alert notifier. KFind is included in the guarded package removal plan. No text editor is forced as a replacement. The live image still offers Calamares.

[The design contract](../framework/design/README.md#sidebar-and-motion-contract) covers shared sidebar surfaces, triggers and motion. CI checks common violations. Visual review is still needed for alignment, color, touch targets, contrast and reduced-motion behavior.

## Release and recovery

The signed bundle includes source and build trees at fixed paths. The updater validates ownership and signatures before installation. A new bundle can describe its stages. Previous bundles still use the legacy progress reader. The compatibility wrapper at [updater/waveos-health](../updater/waveos-health) is intentionally retained for older installed clients. Keep it when changing release paths.

Health checks require manifests for the registered applications, design, setup and shell in a release bundle. They check installed paths, linked libraries, selected system files and patched package versions. The installer also makes policy changes outside CMake. Recovery reinstalls a previous release when available. It does not promise filesystem snapshots, undo every package change or restore user data.

After staging all components, run `python3 distribution/debian/check.py build/desktop/components artifacts/debs` to check manifests, file ownership, collisions, executable permissions and design dependencies.

Debian staging uses DESTDIR and computes ELF dependencies with dpkg-shlibdeps. These packages assume the corresponding WaveOS base, including its QML imports and policy. They do not run the system's migration scripts or replace the signed bundle updater. Avoid combining package-managed files and direct installation on a production machine until that transition is tested.

For an isolated image build, set `WAVEOS_IMAGE_ROOT` to a trusted, clean, pre-provisioned WaveOS root of the matching version. Use a single filesystem with the kernel and required directories present. The work directory must be separate. Without this variable the original host-copy path remains available. Both paths perform the existing privacy checks. The ISO builder emits a sorted .packages inventory beside the image. Use `WAVEOS_IMAGE_PACKAGES` to require a matching inventory from a reviewed build outside the work directory. This detects package drift. For a locked build, install libfaketime on the builder or set `WAVEOS_FAKETIME_LIB` to its absolute path. Then export a fixed `SOURCE_DATE_EPOCH` and run `sh distribution/iso/inputs.sh "$WAVEOS_IMAGE_ROOT" > /absolute/path/image.lock` on the builder. Keep that reviewed file outside the work directory. Export `WAVEOS_IMAGE_LOCK=/absolute/path/image.lock` with the same epoch for the build. A mismatch in the recorded APT configuration, indices, package status, rsync or mksquashfs stops the build. The epoch sets SquashFS and disc tree timestamps and fixes the GRUB identifier, EFI volume serial and ISO dates. Run `sh tools/build/test-assembly.sh` to compare two independent image assemblies from a fixed tree. Use `bash tools/build/test-image.sh /path/to/WaveOS.iso` alongside the .sha256 and .packages files to verify both boot entries, kernel, initrd, package list and a disposable signing key. Never distribute a test signature as a release signature. The lock detects changes to these inputs. It does not archive packages or guarantee identical ISO bytes. Keep a frozen repository snapshot and a copy of the provisioned root for future builds.

See [remaining technical debt](technical-debt.md) for risks and verification gaps.

## Verification

Run the following from the repository root. The native tests use a temporary data directory and a private D-Bus session.

```sh
python3 scripts/design-check.py
python3 scripts/readme-check.py
python3 scripts/test_release.py
python3 tests/use/test_run.py
sh scripts/tests.sh
sh tools/build/test-native.sh
sh tools/build/test-design.sh build/desktop/components
sh tools/build/smoke.sh build/desktop/components files calculator
sh tools/build/virtual-session.sh build/desktop/components
```

The smoke check starts the built binaries with an isolated home, session bus and offscreen Qt backend. It checks startup and QML errors. The virtual session test runs the shell and Calculator on a private KWin output and exercises Search and the app launcher over D-Bus. It requires KWin, qdbus6, busctl and dbus-run-session. Interactive testing still needs a disposable graphical session. Before distribution, test actual login, lock and logout, menu switching, clipboard, screenshots, display changes, upgrade and failed upgrade recovery. Run the existing behavioral and visual suites. Test the ISO by installing it onto an empty virtual disk. No check above publishes a release.

## Installed desktop checks

[stage.sh](../tools/build/stage.sh) assembles the same component payload for Debian packaging and test desktop refreshes. On a disposable direct install, use a new empty staging directory and stage each built component into it. Run `python3 tools/build/refresh.py STAGE` to check the proposed file set. Review the staging directory and use `sudo python3 tools/build/refresh.py STAGE --apply` only with trusted sources and a trusted stage. Restart the user shell service and reopen the apps after copying. This updates existing files only. Use the installer for migrations, new paths and system policy.

[refresh.py](../tools/build/refresh.py) rejects symlinks, package-owned paths and unsafe file modes. It verifies and flushes the backup under /var/backups before changing any files, replaces each file atomically, verifies content and attempts to restore previous files on an exception. A failed restore is reported after attempting all remaining files. The backup contains a flushed manifest with SHA-256 hashes and modes for both versions. After an interruption, stop concurrent deployments and inspect the backup path printed by the original command. Run `sudo python3 tools/build/refresh.py /var/backups/waveos-desktop-XXXX --restore` using that exact path. This checks all files and reports how many still need recovery. Add `--apply` to restore those files and save the displaced versions in another backup. Rerunning the same recovery skips restored files. Changed files, missing payloads and package ownership conflicts require investigation. This procedure only covers direct-installed files on the mounted system.

Run `sh tools/build/test-settings-panes.sh` to exercise 60 successive requests across Appearance, Desktop & Dock and Default Apps on a private bus.

Run `python3 tools/build/test-accessibility.py` and repeat with `--scaled` for 125% scaling on an installed test desktop. The harness creates a temporary home, Xvfb display and private session bus. It requires xdotool, xauth, Python GI with the Atspi typelib, Pycairo and the Qt accessibility bridge. It verifies keyboard and AT-SPI interactions with real Files and Preview windows. It does not assess spoken output or Wayland magnification.

Use `bash tools/build/test-vm-suspend.sh` from an SSH session in a disposable VirtualBox guest with an unlocked Wayland seat and passwordless sudo. This locks the desktop and requests suspend with a timed wake. Check for the recorded kernel events and a locked session after resume. Unlock at the local display and check that `loginctl show-session SESSION -p LockedHint` reports `no`. The script never accepts a password.

Run `bash tools/build/visual-session.sh OUTPUT` to capture all registered installed apps, Search, the launcher and the desktop. Set `VISUAL_THEME=dark` for dark mode and `VISUAL_CONTRAST=1` to test the high contrast palette. Add `VISUAL_PANES=1` to navigate the installed Settings manifest and verify every manifest entry in order and check for blank or duplicate pane content. Set `VISUAL_SAMPLES=1` to exercise Files, Photos, Preview and Music with temporary folders, copies of bundled wallpapers, a multipage PDF and silent audio. Use a fresh output directory. This runs a private KWin session with Plasma, Xvfb, qdbus6, Python Pillow and a temporary home. It deliberately excludes the system bus. Each PNG is flushed before publication. The [capture checker](../tools/build/check-captures.py) decodes each file and checks that the central region differs visibly from the desktop. It cannot assess correct content, contrast or placement. Inspect full-size captures and use the logged-in test desktop for hardware, authentication and account data.

## Desktop view boundaries

| Entry point | Responsibility | Collaborators |
|---|---|---|
| Dock | Tasks, window state, magnification and placement | [DockPlate](../desktop/shell/qml/DockPlate.qml) draws the background. [DockMenus](../desktop/shell/qml/DockMenus.qml) constructs menus and dispatches the selected action after dismissal. |
| Photos | Collections, selections and editing | [PhotoToolbar](../apps/photos/qml/PhotoToolbar.qml) manages the view controls, search focus and toolbar menus. |
| Search | Query, selection, keyboard commands and layer window | [SearchResults.js](../desktop/shell/qml/SearchResults.js) builds entries and filters. [SearchViews](../desktop/shell/qml/SearchViews.qml) owns scrolling, lists, grids and typed delegates. [SearchModes](../desktop/shell/qml/SearchModes.qml) owns the animated mode buttons. |
| Menu Bar | Menu lifecycle, placement and active app | [ApplicationMenus](../desktop/shell/qml/ApplicationMenus.qml) renders application commands. [StatusItems](../desktop/shell/qml/StatusItems.qml) renders tray, network, battery and clock. |
| Control Center | Editing, persistence and routing | [ControlTiles](../desktop/shell/qml/ControlTiles.qml) supplies the same controls to the catalog and drag previews. [ControlGrid.js](../desktop/shell/qml/ControlGrid.js) computes placement, sizing and the first-run layout. [ControlMetrics](../desktop/shell/qml/ControlMetrics.qml) defines the grid dimensions and material. |
| Widgets | Desktop and notification placement | [WidgetCatalog](../desktop/shell/qml/WidgetCatalog.js) computes placement and overflow. [WidgetBoard](../desktop/shell/qml/WidgetBoard.qml) handles edits and [WidgetMetrics](../desktop/shell/qml/WidgetMetrics.qml) defines geometry. The starter landscape uses bundled artwork. |
| Files | Window lifecycle, dialogs, inter-window transfers | [FileBrowser](../apps/files/qml/FileBrowser.qml) owns tabs, navigation, selection commands and operations. [FilesPreferences](../apps/files/qml/FilesPreferences.qml) persists view settings. [FilesWorkspace](../apps/files/qml/FilesWorkspace.qml) arranges views and chrome. [Navigation.js](../apps/files/qml/Navigation.js) translates key events into model and browser commands. |
| Preview | Document lifetime, window commands and dialogs | [PreviewNavigation](../apps/preview/qml/PreviewNavigation.qml) manages pages, sidebar, bookmarks and zoom. [MarkupController](../apps/preview/qml/MarkupController.qml) handles annotations and edit history. [PreviewPreferences](../apps/preview/qml/PreviewPreferences.qml) persists options. [PdfMatches](../apps/preview/qml/PdfMatches.qml) groups search hits by page and retains the document indices when ranking pages. [FindBar](../apps/preview/qml/FindBar.qml) provides sorting and match navigation. [PreviewWorkspace](../apps/preview/qml/PreviewWorkspace.qml) owns loaders and panels. |

[WindowFrame](../framework/design/WindowFrame.qml) clips the full surface and paints the outer rim. Sidebar and content share the window radius. A maximized window disables both mask layers. Calculator retains its specialized keypad frame.

Scope controllers to the owning window so documents and folder histories stay independent. Pass dependencies into child views through required properties. List delegates use the model index for selection and dispatch commands to the host. Keep commands that operate on file data out of presentation delegates.

Use the installed desktop's D-Bus service owners when checking process identity. A temporary KWin session can have an earlier PID than the real desktop. Run the interactive suite after builds finish so key injection and render timing stay reliable.

## Desktop appearance

[Appearance](../framework/appearance/Appearance.cpp) reads the WaveOS group in kdeglobals for Dock icon style, widget style, desktop widget visibility and glass opacity. The [design singleton](../framework/design/src/Design.cpp) watches the same group for highlight and folder colors and Increase Contrast. Increasing contrast raises foreground contrast and makes translucent surfaces opaque. Automatic selection uses the current accent for text and the installed icon theme for folders. Files keys its folder pixmap cache by tint. The shell and Settings share [system information](../framework/SystemFacts.h). System Information and the shell use [ClipboardWriter](../framework/ClipboardWriter.h) for global menu copies on Wayland. It passes the payload to the desktop clipboard helper on standard input.

The [512 Pixels gallery](https://512pixels.net/projects/aqua-screenshot-library/macos-27-golden-gate/) informed the layout. Reference screenshots are excluded from the desktop payload. The Golden Gate background is a separate illustration. New users get this background when installed. A saved wallpaper or pinned application list takes precedence.
