# Mirai Desktop Shell

> **A standalone, modular Wayland desktop shell built with Quickshell (Qt6/QML) for Arch Linux + Hyprland (Lua).**

Mirai provides a unified Material Design 3 desktop experience anchored by a pill-shaped top bar:
- **Pill Top Bar (`quickshell/modules/bar/`)** — Top-anchored notch pill bar with `compact` and `clock` layout styles, workspace pills, scrolling media card (`NowBarPill` + `MediaPopup`), calendar/weather/notification popup, PipeWire audio mixer, battery & power profiles, BlueZ Bluetooth manager, NetworkManager Wi-Fi & QR sharing, and system telemetry drawer (`SysmonDrawer`).
- **6-View Bottom Deck Launcher (`quickshell/modules/launcher/`)** — Unified deck for Applications, Power actions, Themes, Wallpapers, Clipboard history, and the quick-access File Staging Shelf.
- **Package Manager (`quickshell/modules/pkg/`)** — Standalone Arch Linux & AUR package search, info, install, and removal window (`PkgWindow`).
- **Centralized Settings Application (`quickshell/modules/settings/`)** — Settings window with Appearance, Theme, Wallpaper, Network, Bluetooth, Audio, Displays, Shortcuts, and System pages.
- **Wayland Overlays & Native Services (`quickshell/modules/`, `quickshell/services/`, `src/`)** — Reactive OSD toasts, live package progress overlay, notification toasts, native Polkit authentication agent, Alt+Tab workspace switcher, and low-overhead C daemons.

---

See the [maintenance guide](docs/maintenance.md) for checks, release migration, profiling and rollback.

## Architecture Overview

```
mirai/
├── Makefile                   # Builds native C daemons and deploys Mirai assets
├── install.sh                 # Idempotent Arch Linux bootstrap installer
├── installer/                 # Package lists and numbered bootstrap stages
├── lib/                       # CLI modules and shared deployment code
├── tests/                     # Isolated regression tests and profiling tools
├── bin/                       # Master CLI, IPC dispatcher & helper scripts
│   ├── mirai                  # Start/stop/status/update CLI & IPC wrapper
│   ├── mirai-theme-apply      # Desktop-wide theme compiler & synchronizer
│   ├── mirai-pkg              # Arch & AUR package search/install/remove helper
│   ├── mirai-screenshot       # grim / slurp region, window & output capture
│   ├── mirai-dns              # NetworkManager upstream DNS switcher
│   ├── mirai-wallpaper        # awww wallpaper switcher & thumbnail generator
│   ├── mirai-bluetooth        # BlueZ / bluetoothctl helper CLI
│   ├── mirai-clipboard-monitor# wl-paste clipboard history daemon
│   ├── mirai-network-qr       # qrencode Wi-Fi QR generator
│   ├── default-browser        # Launch the default web browser from desktop entry
│   ├── tui-launch             # Terminal / floating TUI launcher
│   └── webapp-create          # Web app desktop entry creator
├── src/
│   ├── mirai-lockstate-monitor.c # sysfs poll() monitor for CapsLock / NumLock
│   └── mirai-bluetooth-agent.c   # libsystemd D-Bus BlueZ pairing agent
├── hypr/
│   ├── hyprland.lua           # Modular Hyprland Lua entrypoint
│   ├── hyprlock.conf          # Hyprlock configuration
│   ├── keybinds/              # clipboard, mirai, multimedia, tiling, utility
│   └── modules/               # animation, autostart, config, env, gesture, helpers, input, looknfeel, misc, monitors, windowrule
├── kitty/
│   └── kitty.conf             # Kitty terminal configuration
├── nvim/                      # LazyVim starter + Mirai theme live reloader
├── themes/                    # Color schemes, icons.theme, neovim/vscode presets & wallpapers
├── assets/
│   ├── applications/          # Desktop entries for Mirai Settings and App Installer
│   ├── pacman/                # Post-transaction package stamp pacman hook
│   ├── vscodium/              # VSCodium user settings preset
│   └── antigravity/           # Antigravity IDE user settings preset (linked to vscodium preset)
├── zsh/
│   ├── .zshrc                 # Zsh entry config (pokemon-colorscripts + zoxide + plugins)
│   ├── aliases.zsh            # Shell aliases
│   └── functions.zsh          # Helper shell functions
└── quickshell/
    ├── shell.qml              # Root ShellRoot orchestrator & IPC targets
    ├── theme/                 # Design tokens (Appearance, Fonts, Icons, Motion)
    ├── services/              # Shared pragma Singleton reactive backends
    ├── components/            # Shared UI primitives (ActionButton, Slider, WifiQrCode, PowerConfirmDialog, etc.)
    └── modules/
        ├── bar/               # PillBar, SysmonDrawer, and bar widgets/popups
        ├── launcher/          # 6-view bottom deck & views/
        ├── settings/          # SettingsWindow, components/, and pages/
        ├── notifications/     # Wayland notification toast manager
        ├── osd/               # Volume / Mic / Brightness / Refresh / Lock key OSD
        ├── pkg/               # Standalone Arch & AUR App Installer window
        ├── polkit/            # Native PolicyKit authentication agent
        └── switcher/          # Alt+Tab active workspace preview switcher
```

---

## Installation

### Prerequisites
Mirai targets **Arch Linux** running **Hyprland (Lua)** with **Quickshell** (`quickshell-git`).

Run the installer:
```bash
git clone <repo-url> mirai
cd mirai
./install.sh
```

Preview installation actions without modifying the filesystem:
```bash
./install.sh --dry-run
```

Skip package checks or select individual installer stages:
```bash
./install.sh --skip-deps
./install.sh --step dotfiles
```

The installer:
1. Backs up existing configs (`~/.config/{hypr,kitty,nvim,quickshell,zsh,btop,themes,mimeapps.list,gtk-3.0/bookmarks}`, `~/.zshrc`, editor settings, `~/.local/share/mirai`) unless `--skip-backup` is passed.
2. Installs pacman (including `mpv`, `imv`, `awww`, `xdg-user-dirs`, `gum`, `playerctl`, etc.) and AUR dependencies (`quickshell-git`, `ttf-rubik-vf`, `localsend-bin`, `bibata-cursor-theme-bin`, `brave-origin-bin`, `vscodium-bin`, `pokemon-colorscripts-git`, `yaru-icon-theme`), bootstrapping `yay-bin` if needed, and enables system/user services (`bluetooth`, `NetworkManager`, `power-profiles-daemon`, `sddm`, `pipewire`).
3. Ensures Nerd Fonts, Material Symbols, CJK/Emoji fonts, `MaterialSymbolsRounded.ttf`, `Deutschlander`, and hicolor icon theme indexes are available.
4. Compiles `src/mirai-lockstate-monitor.c` and `src/mirai-bluetooth-agent.c` to `~/.local/bin/` and deploys `quickshell/` under `~/.local/share/mirai/`.
5. Deploys `hypr/` under `~/.local/share/mirai/` with `MIRAI-MANAGED-STUB` entrypoints at `~/.config/hypr/{hyprland.lua,hyprlock.conf}`, plus `kitty/`, `zsh/`, VSCodium, and Antigravity IDE configs (without modifying GTK 3/4 CSS or live CSS reload).
6. Deploys `nvim/`, bootstraps `lazy.nvim`, and runs headless plugin sync (`--skip-nvim` to skip).
7. Preserves existing galleries. On an empty gallery it deploys `themes/` (`~/.config/themes/`) and links wallpapers (`~/Pictures/Background/`, `~/.local/share/wallpapers/`), configures Nautilus bookmarks (`Downloads`, `Documents`, `Videos`, `Music`, `Pictures`) and `imv`/`mpv` default MIME associations (`~/.config/mimeapps.list`), compiles `color.conf`, `hyprlock-color.conf`, and `btop.theme` via `mirai-theme-apply`, and initializes `~/.local/share/mirai/.config.json`.
8. Deploys CLI scripts (`bin/*`) to `~/.local/bin/`, `~/.local/share/applications/{mirai-settings,mirai-pkg}.desktop`, updates per-user shell paths, and records `~/.local/state/mirai/repo-path`.
9. Configures `/etc/shells`, `~/.zshrc`, and default Zsh login shell (`--skip-zsh` to skip) alongside `/etc/pacman.d/hooks/99-mirai-pkg-sync.hook`.

---

## Default Keybindings

| Keybinding | Action |
| :--- | :--- |
| `ALT + SPACE` | Toggle App Launcher Deck |
| `SUPER + ESCAPE` | Open Power Actions Deck |
| `SUPER + SPACE` | Open Wallpaper Gallery Deck |
| `SUPER + ALT + SPACE` | Open Theme Palette Deck |
| `SUPER + ,` | Open Settings Window |
| `SUPER + B` | Toggle Top Pill Bar Visibility |
| `SUPER + ALT + B` | Toggle Compositor Dual-Alpha Blur |
| `SUPER + SHIFT + B` | Toggle System Monitor Drawer |
| `SUPER + S` | Toggle File Staging Shelf |
| `SUPER + V` / `SUPER + SHIFT + V` | Toggle / Clear Clipboard History |
| `SUPER + I` | Open Package Manager Window |
| `SUPER + SHIFT + C` | Launch Floating `webapp-create` TUI |
| `SUPER + SHIFT + T` | Launch Floating `btop` Monitor |
| `ALT + TAB` / `ALT + SHIFT + TAB` | Active Workspace Switcher |
| `PRINT` / `ALT + PRINT` / `SHIFT + PRINT` | Region / Window / Clipboard-Region Screenshot |
| `SUPER + SHIFT + R` | Cycle Display Refresh Rate |
| `XF86Audio*` / `XF86MonBrightness*` | Volume, Mic, Media & Brightness Controls via OSD |
| `XF86Touchpad*` | Toggle / Enable / Disable Touchpad |

---

## Configuration Schema (`~/.local/share/mirai/.config.json`)

Mirai saves preferences changed through Settings, the bar, and supported IPC commands. Run `mirai config get` to inspect them. The optional `session` section records confirmed radio and power choices, the touchpad and backlight device, and output audio preferences. Existing configurations work without it.

Mirai stores confirmed refresh rates and scales separately under `$XDG_STATE_HOME/mirai/displays.json` (normally `~/.local/state/mirai/displays.json`). Each entry matches the connector, display identity and resolution. Mirai checks the available modes on startup, monitor hotplug and Hyprland configuration reload. A change made directly through another tool does not create a Mirai preference.

The base configuration looks like this.

```json
{
  "bar": {
    "visible": true,
    "pillStyle": "compact",
    "showBorder": false,
    "batteryStyle": "icon"
  },
  "appearance": {
    "theme": "gruvbox",
    "wallpaper": "",
    "blurEnabled": true,
    "iconPack": "material",
    "textFont": "JetBrainsMono Nerd Font",
    "monoFont": "JetBrainsMono Nerd Font",
    "textSize": 12
  },
  "notifications": {
    "dnd": false
  },
  "network": {
    "dnsProvider": "DHCP"
  },
  "bluetooth": {
    "autoConnect": true,
    "lastDeviceAddress": "",
    "lastDeviceName": ""
  },
  "audio": {
    "maxVolume": 100
  },
  "borders": {
    "polkitInput": false
  }
}
```

---

## CLI Usage (`bin/mirai`)

```bash
# Daemon Lifecycle
mirai start                     # Start Mirai shell daemon
mirai stop                      # Stop Mirai shell daemon
mirai restart                   # Restart Mirai shell daemon
mirai status                    # Check runtime PID, IPC health, bar style & theme
mirai paths                     # Print active QML, Hyprland, config, theme & state paths
mirai update [--force]          # Pull, stage and switch runtime releases
mirai update --check            # Validate the local checkout without activating it
mirai rollback                  # Restore the previous complete release
mirai version                   # Show the deployed Git revision
mirai doctor                    # Check dependencies and runtime paths
mirai logs [--follow] [name]    # Read update, install or shell logs

# Bar & Surfaces
mirai bar [toggle|show|hide|compact|clock|style]
mirai settings [page]           # Open Settings (appearance, theme, wallpaper, network, bluetooth, audio, displays, shortcuts, system)
mirai launcher                  # Toggle bottom deck launcher
mirai switcher [open|close|toggle]
mirai sysmon                    # Toggle system resource drawer
mirai powermenu                 # Toggle power menu view

# Features
mirai theme [switch|get|list|toggle]
mirai wallpaper [set|next|prev|toggle]
mirai blur [toggle|on|off]
mirai clipboard [toggle|clear]
mirai shelf [toggle|open|close|clear|add ...]
mirai pkg [open|toggle|search|install|remove]
```
