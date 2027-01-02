# Maintaining Mirai

## Build and test

Use a regular Arch Linux user with Git, Python 3, Make, a C compiler, libsystemd headers, Lua, Node.js, Qt 6 declarative tools and Quickshell installed.

- `make` builds both helpers under `build/`.
- `make lint` checks shell, Python, Lua and QML. QML syntax errors, duplicate property bindings and signal handler naming conflicts fail the check. Other diagnostics are reported as a count. Run `/usr/lib/qt6/bin/qmllint $(find quickshell -name '*.qml')` for details.
- `make test` uses temporary XDG directories and simulated session commands. It exercises migration, rollback, lock contention, preflight, failed builds, configuration preservation, search ranking and Bluetooth classification.
- `make check` combines the above. GitHub Actions runs it in an Arch container.
- `make test-icons` renders both icon packs offscreen at five font sizes and three display scales. It requires Qt 6 QML, ImageMagick, Material Symbols Rounded and JetBrainsMono Nerd Font Propo. It checks alignment, overflow, pack switching, spinner reset and the rotated power-menu lock. On a graphics host, run `QT_QUICK_BACKEND=rhi make test-icons` to check the lock with texture filtering.
- `node tests/benchmark.js` measures package filtering on a synthetic index. Pass a different PackageModel.js as the first argument for comparison.
- `bash tests/profile.sh PID` samples an already running Quickshell process for ten seconds. Compare idle and active windows under the same workload.

## Deployment and recovery

Use `./install.sh --dry-run` to preview the full bootstrap. Each numbered stage lives under `installer/stages/`. The package lists live in `installer/packages.sh`. The full installer can modify desktop preferences, shell startup files, packages and services. Back up personal configuration before running it.

For an existing installation moving to this layout, run `make deploy` from the checkout once. This builds and activates the runtime only. Restart the running shell with `mirai restart`. The broader `make install` also copies desktop entries and missing configuration files. Both support a staging prefix through `DESTDIR`.

`lib/deploy.py` builds a candidate under `$XDG_DATA_HOME/mirai/releases/` and checks entry points, CLI syntax, executables and QML compilation when qmlcachegen is available. Stable per-user links point through `current`. Existing files at those managed paths are moved to hidden sibling backups with a `.before-release-` suffix during migration. The first migration installs links individually. Subsequent releases switch through a single rename of the current link.

- `mirai update --check` builds the local checkout without pulling or switching releases.
- `mirai update` requests a fast-forward pull when an upstream exists. If session reload or restart fails, it attempts to restore the previous release.
- `mirai rollback` exchanges the active and previous releases. This requires a previous complete release. It leaves the Git checkout, user settings, themes and wallpapers alone.
- `mirai version` reports the staged source revision. Partial installer stages can combine files from different revisions.
- `mirai doctor` checks runtime commands and paths. `mirai logs [--follow] [install|update|shell]` reads logs under the Mirai state directory.

Keep the checkout available for updates. Release directories and legacy backups are retained, so disk use grows with deployments. Rollback does not reverse system package changes or the initial migration. If a legacy installation created system-wide links to a user's bin directory, those links are left untouched.

## Component boundaries

The CLI sources runtime, terminal, IPC and update modules from `lib/`. Keep the explicit command list in the deployment script synchronized when adding helpers. Add a regression test for each new failure mode.

The launcher owns focus, navigation and transitions. Its six views live in `quickshell/modules/launcher/views/`. PackageSearch owns indexing and local and online searches. PkgWindow owns navigation, details and its lazy window. BluetoothDevices groups adapter devices in one pass. MiraiPaths provides XDG roots for QML services.

Settings without a schema version use version 1. ConfigService skips explicit saves for newer schemas. Add migrations before changing the stored schema. Preserve existing user assets and test with an isolated home.

## Session checks before release

On Hyprland, open each launcher mode, test keyboard navigation and Escape, change focus across monitors, open package details and check search cancellation. Check notifications, Bluetooth device changes and the idle system monitor. Verify the running shell restarts after an update and a rollback. Run these checks on a test account with its own settings.

## Session preferences

Use `make test-session` with Quickshell and dbus-run-session installed. The test starts two offscreen shells with the same temporary settings file. A separate run loads the service modules against a fake monitor with system D-Bus disconnected. Backend availability warnings are expected in this test.

The first explicit change in Mirai establishes the preference. The power and radio controls wait for backend confirmation. Restore attempts are bounded so they do not keep overriding later changes. If the hardware is blocked or performance mode is unavailable, Mirai keeps the saved value for future starts. Wi-Fi credentials remain with NetworkManager. DNS changes apply to active network profiles. Mirai does not reapply DNS to unrelated networks on startup.

Brightness and touchpad settings require a matching device. Output volume is limited by the saved maximum and only restored for the same named sink. Mirai can restore an output mute but leaves an existing system mute in place. Microphone mute and routing are left to the audio session manager.

Display preferences are independent of releases and survive rollback. To return display management to Hyprland, stop Mirai and move `displays.json` out of the Mirai state directory before restarting. To reset only radio and power choices, remove their entries from the `session` object in the settings file while the shell is stopped.

## Settings and updates

Open About with `mirai settings about`. Daily checks run when connected by Ethernet or Wi-Fi and can be disabled in About. They fetch origin/main without changing the working tree. Installation requires a clean tracked checkout on main, an upstream of origin/main, a fast-forward path and explicit confirmation. The detached installer uses the reviewed commit and the existing deployment lock and recovery path. After a restart, reopen About for the result or run `mirai logs update`.

Use `mirai updates status` for cached JSON, `mirai updates check` for a remote check and `mirai updates info` for system details. The cache lives in the Mirai state directory as `updates.json`. The existing `mirai update --check` still validates only the local build.
