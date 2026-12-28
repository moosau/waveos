# WaveOS architecture review

This review describes the original snapshot. References to retired apps describe the original snapshot at fb7895e. See [the implementation guide](architecture.md) for the current layout.

Reviewed version 0.10.0 at `fb7895e`. This is a repository-wide architecture review. It inventories every tracked path, maps the 23 production apps, and follows selected build, session, UI, preference and release paths in depth. It does not certify every feature, hardware combination or line of code.

Local verification on Windows with Git Bash passed the design and README checks. The release tooling suite ran 104 tests with 102 passing and two skipped. All 20 use-harness tests passed. The Linux desktop, visual suite, installation and rollback were not run. The manifest finding was reproduced separately with a temporary CMake project.

## Verdict

WaveOS has a coherent product architecture and uneven implementation discipline. Ubuntu owns the base, KWin owns compositing, Plasma supplies session infrastructure, and WaveOS owns a substantial shell, app suite and system integration. Keeping those boundaries is sensible. The recurring weakness is that adding a feature often means copying machinery or coordinating several files by convention. The work to make the next release reliable is growing with every app.

The strongest evidence of engineering is in the failure paths. The shell has bounded startup retries, the updater checks compatibility and can reinstall a previous release, and the test harness exercises the desktop after reboot. The strongest evidence of rushed growth is in the interfaces between components. A progress reader parses shell source, Settings knows private shell file keys, and a shared window implementation exists in 22 separate copies.

## What runs

```text
Ubuntu 26.04 + KDE packages + selected WaveOS rebuilds
  SDDM greeter -> Plasma Wayland session
    KWin -> decoration, glass, overview, shortcuts and window management
    plasmashell -> desktop containment, wallpaper integration, panels removed
    plasma-core.target -> waveos-shell.service -> keeper -> waveos-shell
      one Qt event loop and QML engine
      menu bar, Dock, Search, notifications, screenshots, widgets, dialogs
    independent apps -> Qt Quick + WaveOS.Design + app-specific C++ and QML
    background work -> session agents, D-Bus activation, timers, system services
```

Read [apply.sh](../apply.sh), [desktop layout](../desktop/layout.js), [shell service](../core/session/plasma/waveos-shell.service), [keeper](../core/session/plasma/waveos-shell-keeper) and [shell entry point](../desktop/shell/src/main.cpp) in that order. Account setup changes the Plasma layout. It removes existing panels, so testing in an established personal profile can change that profile. The service orders startup after plasmashell and kded. The keeper gives up after five consecutive runs shorter than ten seconds. A shell restart can leave ordinary application windows running. A failure to create a QML root object can bring down all shell surfaces together.

The [development session](../core/session/standalone/waveos-session) goes straight to KWin. Its [session script](../core/session/standalone/waveos-session-apps) starts either the fallback shell or a wallpaper-only fallback alongside the main shell. KWin ties session lifetime to that script. An exit of the main shell here has different consequences from an exit under the Plasma keeper. The fallback is chosen by executable availability. It is not automatic crash recovery for the production desktop.

## Source layout and responsibilities

The checkout contains 2,036 tracked files, including 581 QML files, 181 C++ implementation files, 171 headers, 115 shell scripts with a .sh suffix and 35 CMakeLists files. These are file counts including vendored sources. Assets, generated tokens, extensionless tools and downstream patches make a single lines-of-code figure misleading.

| Area | What it actually owns | Assessment |
|---|---|---|
| [shell](../desktop/shell) | C++ adapters, QML windows, clipboard and file-search helpers | Good process boundary against KWin. Too much synchronous work and implicit global state inside it. |
| [desktop](../desktop), [windows](../compositor), [dock](../desktop/dock) | Plasma layout, wallpaper and KWin scripts, effects, decoration, legacy dock removal | The active Dock lives in desktop/shell/qml. Move cleanup into versioned migrations eventually. |
| [login](../system/login), [setup](../system/setup), [screens](../system/screens) | Greeter and locker integration, onboarding, secondary desktop | Test login, lock, resume and second-desktop isolation as distinct lifecycles. |
| [shared](../framework) | Design module, icons, window helpers, accounts, PIM, appearance, hardware and update adapters | Best place to consolidate app infrastructure. Some shared sources are compiled directly into each consumer. |
| [widgets](../distribution/patches), [gtk](../distribution/gtk) | Downstream Qt/KDE changes and appearance integration for other apps | Broad consistency at the cost of tracking upstream changes. |
| [system](../system) | Boot visuals, colors, icons, first login, cleanup, crash reporting, package removal | Split installation policy from migrations and runtime services as this expands. |
| [installer](../distribution/installer), [iso](../distribution/iso) | Calamares integration and live image assembled from a running installation | Practical for a development machine. Reproducibility depends on controlling that machine. |
| [updater](../system/updater), [scripts](../scripts), [.github](../.github) | Signed bundles, update and recovery, VM orchestration, release checks | Substantial engineering. Too many contracts depend on file layout and shell text. |
| [tests](../tests) | Visual baselines, behavioral scenarios, helper processes, manual expectations | Valuable release coverage. Fast tests for individual components are much thinner. |
| [packages](../experiments), [apps](../apps), [packaging](../packaging), [docker](../docker) | Standalone kit, preferences, fallback shell, gallery, compact settings, development session and environment | A second build profile. The names imply these contain the production suite. |

## The 23 production apps

Most apps follow a useful convention of a local CMake project, build and install wrappers, a desktop entry, QML views and a C++ entry point. These are code landmarks and suggested checks, not claims that each workflow passed.

| Applications | Code to inspect | Highest-value boundary to test |
|---|---|---|
| [Files](../apps/files/src) | FolderModel, FileOps, Places, D-Bus FileManager1 activation | Cancelled moves, disconnected locations, conflicting names and stale model updates |
| TextEdit, [Preview](../apps/preview/src) | DocumentHandler, Rtf, Annotations, PictureEditor | Save and reopen after edits, failure during replacement, format fidelity |
| [Photos](../apps/photos/src), [Music](../apps/music/src), [Voice Memos](../apps/voicememos/src) | Library and models, thumbnails, render, MPRIS, recording and noise suppression | Cancellation, missing media, large libraries, audio device loss |
| Calendar, Contacts, Reminders | Shared Evolution Data Server adapter and Calendar agent | Offline edits, missing runtime libraries, duplicate reminders, time zone transitions |
| Notes, Stickies | NoteDocument, Store, StickyText | Recovery from interrupted saves and concurrent edits |
| [Calculator](../apps/calculator), [Clock](../apps/clock/src), [Weather](../apps/weather/src), Dictionary | QML engine tests, ExchangeRates, Schedule, Timers, WeatherStore, WordList | Locale, stale remote data, clock changes and suspend |
| [Activity Monitor](../apps/activitymonitor/src), [Console](../apps/console/src), [System Information](../apps/systeminformation/src) | Monitor, Journal, SystemInfo | Short-lived processes, journal permissions and unavailable hardware |
| [Disk Utility](../apps/diskutility/src), [Passwords](../apps/passwords/src), [Store](../apps/store/src), [Font Book](../apps/fontbook/src) | Disks, Keyring, Store, Snapd, FontLibrary | Authorization cancellation, target changes, interrupted operations and partial installs |
| [Settings](../apps/settings/src) | Prefs, Machine, Controllers, device and policy adapters | Settings round trips across shell restart and login, absent services and competing changes |

The PIM helper is a model worth repeating. It collects dependencies and shared source lists in one place while keeping apps independently buildable. The [design module](../framework/design/README.md) does the equivalent for controls. Use those existing patterns before introducing any new framework.

The app backends also show deliberate reuse of Linux services. [Disk Utility](../apps/diskutility/src/Disks.cpp) talks to UDisks2, [Passwords](../apps/passwords/src/Keyring.cpp) uses Secret Service, and [Music](../apps/music/src/Library.cpp) and [Photos](../apps/photos/src/Library.cpp) move scanning to low-priority worker threads. These are useful counterexamples to the blocking calls in the shell.

## Findings in priority order

### Immediate data integrity concern in Stickies

Stickies.cpp lines 108–129 convert JSON to an array without checking parse errors or the top-level type. Invalid input can become an empty list. Failure to open an existing file follows the first-launch path. A later save can replace recoverable content, and writeNow stops its timer without reporting an open or commit failure. TextEdit lines 874–880 already demonstrates a better pattern by checking commit before clearing modified state.

Distinguish missing, unreadable and malformed files. Preserve the original on failure, disable automatic replacement until recovery, retain dirty state and surface save failures. Test truncated JSON, a read failure and a failed commit using a temporary profile. This risk was identified by inspection, without reproducing data loss.

### 1. Update health can report success without checking the final installed path

[waveos-health](../system/updater/waveos-health) iterates CMake install manifests with `while IFS= read -r file; do`. A final unterminated line sets the variable but returns failure. A disposable CMake 4.3.1 install produced a one-entry manifest without a trailing newline. The same loop processed zero entries in Git Bash. [Files](../apps/files/CMakeLists.txt) installs its D-Bus activation file last, for example. This demonstrates a real validation gap. The exact missing path on a release machine depends on its generated manifest.

Use `while IFS= read -r file || [ -n "$file" ]; do` and test missing first, middle, last and only entries with both newline styles. Also record the expected components separately. Finding one manifest does not establish that all expected manifests exist. Include services and scripts installed outside CMake in the inventory.

### 2. One slow client can stall the whole shell

[AppMenu.cpp](../desktop/shell/src/AppMenu.cpp) lines 194–203 issue two sequential blocking D-Bus requests with a 700 ms timeout each. [MenuBar.qml](../desktop/shell/qml/MenuBar.qml) calls the method directly, including at lines 384, 495 and 775. Both timeouts together can consume roughly 1.4 seconds per lookup. This is a code-derived worst case, not a measured freeze. The same event loop hosts the Dock and Search.

Preserve the ordering of AboutToShow and GetLayout using asynchronous replies. Cache by service, object path and menu ID. Discard replies when focus changes. Test with a deliberately slow fake menu provider while interacting with the Dock. Audit [InputSources](../desktop/shell/src/InputSources.cpp) and [Clipboard](../desktop/shell/src/Clipboard.cpp) next. Blocking inside a dedicated helper process is a different risk.

### 3. Installation and rollback are coupled to the build machine

[release-build.sh](../scripts/release-build.sh) installs the checkout in a VM, retains source and build directories at fixed paths and records compatible Ubuntu packages. [waveos-update](../system/updater/waveos-update) verifies the manifest, checks compatibility, can adjust Ubuntu packages and can compile from source for online updates. It reinstalls an earlier release on failure when one is available. This does not guarantee restoration of all Ubuntu package versions, user configuration or files introduced by the failed release.

Start with a test that installs version A, fails partway through B, returns to A and compares files, package versions, holds, service activation and the next login. Add a case for a file introduced only in B. Prefer staged installation into a clean root and package-owned files. Migrate one small app to a Debian package first. Keep the existing signature and compatibility checks during migration.

[install-patched.sh](../scripts/install-patched.sh) holds installed sibling binaries from a patched source package. This creates an ongoing duty to detect newer upstream builds and rebuild promptly. Track source version, patch purpose, affected binaries, owner and a condition for retiring each patch. [distribution/iso/build.sh](../distribution/iso/build.sh) copies the running root with exclusions. Build in a fresh disposable machine, record installed packages and compare two image inventories from the same inputs.

### 4. The build graph is implicit

[Root CMake](../CMakeLists.txt) configures five standalone subprojects with a Qt 6.6 minimum. The [production design module](../framework/design/CMakeLists.txt) asks for Qt 6.9. [install.sh](../install.sh) line 25 lists 34 stages. [install-dev.sh](../packaging/install-dev.sh) and [install-waveos-stack.sh](../packaging/install-waveos-stack.sh) each repeat the app list. The updater parses the spelling of STAGES using sed to count progress. A successful root build proves little about a production release.

Keep independent app builds. Add named profiles for the full desktop and standalone session. Maintain a component manifest for app IDs, directories, targets, dependencies, install outputs and test entry points. Let the installer expose a machine-readable stage list. Leave package installation, system configuration and account migration as explicit operations outside normal compilation.

### 5. App scaffolding was copied too far

All 22 tracked WindowShadow.cpp files match byte for byte, each 160 lines. Of 22 matching header filenames, 21 are identical. Consolidating the implementation removes 3,360 redundant lines. Compare the exceptional header first. Start with two apps and use existing visual baselines to check appearance and scaling before migrating the others. Keep app-specific menus and layout where behavior differs. The 23 AppMenuBar.qml filenames alone do not establish duplication.

### 6. Shell and Settings share undocumented contracts

[DateTime.qml](../apps/settings/qml/panes/DateTime.qml) reads and writes the Clock/Use24Hour key in waveosshellrc. [Prefs.cpp](../apps/settings/src/Prefs.cpp) provides generic file access and [ShellPrefs.cpp](../desktop/shell/src/ShellPrefs.cpp) watches for changes. The standalone kit has a separate JSON preference store. Decide which settings cross profiles. Give each shared key a type, default, owner and migration test. A shared KConfig schema is sufficient for simple values. Use a service for operations that require ordering, validation or live hardware.

[Search.qml](../desktop/shell/qml/Search.qml) has 2,423 lines including result construction, filtering, actions, navigation and presentation. Start by extracting result construction and ranking into a testable model. Keep navigation and animation in QML. The issue is how many unrelated behaviors change together. File length alone is a poor refactoring target.

### 7. Feedback arrives late

The only tracked GitHub workflow is a manually dispatched release on a self-hosted Windows runner. [release.sh](../scripts/release.sh) includes local checks, VM testing, screenshot comparison and crash checks. There are 19 reference screens and 72 listed use tasks. [run.sh](../tests/use/run.sh) excludes others.open and permits partial or skipped tasks. [scripts/tests.sh](../scripts/tests.sh) currently discovers two QML test files, Calculator and shell handover. Python tests cover additional tooling.

Run inexpensive checks on each pull request without signing credentials. Add offscreen model tests and a private D-Bus test fixture. Make skipped critical scenarios visible separately. Keep VM tests for rendering, login, hardware interactions, updates and recovery.

## Public projects worth studying

| Project | Architectural difference | What WaveOS can borrow |
|---|---|---|
| [pearOS package recipes](https://github.com/pearOS-archlinux/pkgbuilds) and [ISO builder](https://github.com/pearOS-archlinux/iso) | The published Arch recipes separate Plasma 6 dock, settings, apps, themes and keyring. WaveOS embeds the Dock in its own shell. | Make components independently installable and give the image builder a declared package set. The package boundaries are transferable to Ubuntu. |
| [Cutefish architecture](https://github.com/cutefishos/cutefish/blob/main/docs/architecture.md) and [core](https://github.com/cutefishos/cutefish-core) | The current architecture describes a custom Wayland compositor with an embedded Skia shell, session daemons, shared clients and headless tests. A shell crash can end that session. | Adopt explicit readiness, asynchronous clients, preference ownership and fake services. Retain the isolation WaveOS gets from KWin. |
| [elementary OS](https://github.com/elementary/os), [Granite](https://github.com/elementary/granite), [Gala](https://github.com/elementary/gala) | Image building, shared UI utilities and window management have distinct projects. | Give the WaveOS toolkit a clear consumer API and keep image assembly independent. These boundaries can live in one repository. |
| [helloSystem components](https://github.com/helloSystem/hello/wiki/Components) and [repositories](https://github.com/helloSystem) | Its component inventory records choices and alternatives for the menu, file manager and desktop. Some entries are historical. | Publish a short ownership map covering what WaveOS builds, configures, patches or delegates. |

WaveOS already records [pearOS artwork provenance](../system/icons/artwork/README.md). That establishes asset reuse. It does not establish that either project shares the same shell architecture. Public comparisons are based on the linked repositories and documentation, without building the other distributions.

## Recommended sequence

1. Guard Stickies recovery, fix the manifest loop and add regression tests. Make menus asynchronous. Run the fast checks on pull requests.
2. Extract window shadows, document build profiles and centralize app registration. Require a new app to register once.
3. Give shell settings a schema, extract the search model and test slow or absent desktop services.
4. Prove rollback with fault injection. Package one app, then the design runtime and shell. Build images from a controlled base.

Keep the monorepo, Qt Quick, KWin and app process boundaries. Defer directory moves until build and test discovery no longer rely on the current depth. A premature move into apps/ would break assumptions such as the single-level glob in scripts/tests.sh.
