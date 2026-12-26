#!/usr/bin/env bash
# ==============================================================================
# Mirai: Arch Linux + Hyprland + Quickshell Unattended Bootstrap Suite
# ==============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$SCRIPT_DIR"

CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"
BIN_DIR="${XDG_BIN_HOME:-$HOME/.local/bin}"

MIRAI_DATA_DIR="$DATA_HOME/mirai"
MIRAI_QML_DIR="$MIRAI_DATA_DIR/quickshell"
MIRAI_HYPR_DIR="$MIRAI_DATA_DIR/hypr"
MIRAI_ZSH_DIR="$MIRAI_DATA_DIR/zsh"
MIRAI_STATE_DIR="$STATE_HOME/mirai"
HYPR_STUB_DIR="$CONFIG_HOME/hypr"

TARGET_STEP=""
DRY_RUN=0
SKIP_BACKUP=0
SKIP_DEPS=0
SKIP_FONTS=0
SKIP_NVIM=0
SKIP_ZSH=0
FORCE=0

usage() {
    cat <<'EOF'
Usage: ./install.sh [OPTIONS]

Modular, unattended Arch Linux bootstrap installer for Mirai.

Options:
  -h, --help              Show this help message and exit
  -s, --step <STEP>       Run only a specific installation stage:
                            00, backup     - Pre-installation configuration backup
                            01, deps       - Core pacman & AUR dependencies + services
                            02, fonts      - Nerd Fonts, Material Symbols, CJK & Hyprlock fonts
                            03, quickshell - Native C helpers & Quickshell QML deployment
                            04, dotfiles   - Hyprland stubs, Kitty, Zsh, VSCodium & Antigravity configs
                            05, nvim       - Neovim configuration & Lazy.nvim headless plugin sync
                            06, assets     - Themes, wallpapers, btop theme compilation & .config.json
                            07, scripts    - CLI binaries, PATH setup & desktop entries
                            08, zsh        - Zsh shell plugins, ~/.zshrc & default shell configuration
  --skip-backup           Skip the pre-installation configuration backup
  --skip-deps             Skip installing pacman and AUR packages (alias: --no-packages)
  --skip-fonts            Skip font installation and font cache updates
  --skip-nvim             Skip Neovim configuration and plugin sync
  --skip-zsh              Skip Zsh configuration and default login shell change
  --dry-run               Preview actions without modifying the filesystem
  --force, -f             Overwrite existing ~/.zshrc and proceed without non-Arch prompt
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        -h|--help)
            usage
            exit 0
            ;;
        -s|--step)
            if [[ $# -lt 2 ]]; then
                echo "Error: --step requires an argument." >&2
                exit 1
            fi
            TARGET_STEP="$2"
            shift 2
            ;;
        --skip-backup)
            SKIP_BACKUP=1
            shift
            ;;
        --skip-deps|--no-packages)
            SKIP_DEPS=1
            shift
            ;;
        --skip-fonts)
            SKIP_FONTS=1
            shift
            ;;
        --skip-nvim)
            SKIP_NVIM=1
            shift
            ;;
        --skip-zsh)
            SKIP_ZSH=1
            shift
            ;;
        --dry-run)
            DRY_RUN=1
            shift
            ;;
        --force|-f)
            FORCE=1
            shift
            ;;
        *)
            echo "Error: Unknown option '$1'." >&2
            usage
            exit 1
            ;;
    esac
done

if [[ $EUID -eq 0 ]]; then
    echo "Error: Do not execute ./install.sh directly as root or with sudo." >&2
    echo "Run as your regular user. Administrative privileges will be requested when needed." >&2
    exit 1
fi

echo "=============================================================================="
echo "                  Mirai Desktop Shell Installer (Arch Linux)                 "
echo "=============================================================================="

if [[ ! -f /etc/arch-release && ! -f /etc/artix-release ]] && ! command -v pacman >/dev/null 2>&1; then
    echo "Warning: Arch Linux (pacman) not detected. Mirai targets Arch Linux." >&2
    if [[ $FORCE -ne 1 && $DRY_RUN -ne 1 ]]; then
        read -rp "Continue anyway? [y/N]: " confirm
        if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
            echo "Installation aborted."
            exit 1
        fi
    fi
fi

# ------------------------------------------------------------------------------
# Package Definitions (Aligned with QDeck without GTK3/4 live CSS reload)
# ------------------------------------------------------------------------------
CORE_PACMAN_PKGS=(
    # Build tools & VCS
    base-devel git curl wget unzip file jq desktop-file-utils
    # Wayland compositor, lock/idle, display manager & portals
    hyprland hyprlock hypridle sddm awww
    xdg-desktop-portal-hyprland xdg-desktop-portal-gtk xdg-utils xdg-user-dirs
    grim slurp libnotify nautilus wl-clipboard imv mpv pinta imagemagick playerctl
    # Terminal, shell, editor & system tools
    kitty zsh zsh-autosuggestions zsh-syntax-highlighting
    btop eza fzf zoxide gum
    neovim make ripgrep fd tar
    # Fonts
    ttf-jetbrains-mono-nerd ttf-material-symbols-variable ttf-material-icons
    noto-fonts noto-fonts-cjk noto-fonts-emoji
    # Audio, Bluetooth & hardware controls
    pipewire pipewire-pulse wireplumber pavucontrol
    bluez bluez-utils
    brightnessctl upower power-profiles-daemon networkmanager qrencode
    # Qt6 & Wayland runtime
    qt6-base qt6-declarative qt6-wayland qt6-svg qt6-5compat qt6-multimedia qt6-shadertools gcc
)

FONT_PACMAN_PKGS=(
    ttf-jetbrains-mono-nerd
    ttf-material-symbols-variable
    ttf-material-icons
    noto-fonts
    noto-fonts-cjk
    noto-fonts-emoji
)

REQUIRED_AUR_PKGS=(
    quickshell-git
    ttf-rubik-vf
)

OPTIONAL_AUR_PKGS=(
    localsend-bin
    bibata-cursor-theme-bin
    brave-origin-bin
    vscodium-bin
    pokemon-colorscripts-git
    yaru-icon-theme
)

detect_aur_helper() {
    if command -v paru >/dev/null 2>&1; then
        echo "paru"
    elif command -v yay >/dev/null 2>&1; then
        echo "yay"
    else
        echo ""
    fi
}

ensure_aur_helper() {
    local helper
    helper="$(detect_aur_helper)"
    if [[ -n "$helper" ]]; then
        echo "$helper"
        return 0
    fi

    echo "==> [deps] Neither yay nor paru found. Bootstrapping yay-bin from AUR..."
    sudo pacman -S --needed --noconfirm base-devel git

    local build_dir
    build_dir="$(mktemp -d /tmp/aur-yay.XXXXXX)"
    if git clone --depth=1 https://aur.archlinux.org/yay-bin.git "$build_dir/yay" 2>/dev/null ||
       git clone --depth=1 https://aur.archlinux.org/yay.git "$build_dir/yay"; then
        (
            cd "$build_dir/yay"
            makepkg -si --noconfirm --needed
        )
        rm -rf "$build_dir"
        echo "yay"
        return 0
    fi

    rm -rf "$build_dir"
    echo "Warning: Failed to install yay from AUR; continuing without AUR helper." >&2
    echo ""
}

PACMAN_SYNCED=0

install_pacman_list() {
    local missing=()
    local pkg
    for pkg in "$@"; do
        if ! pacman -Qi "$pkg" >/dev/null 2>&1; then
            missing+=("$pkg")
        fi
    done
    if [[ ${#missing[@]} -gt 0 ]]; then
        echo "  Installing missing pacman packages: ${missing[*]}"
        if [[ $PACMAN_SYNCED -eq 0 ]]; then
            sudo pacman -Syu --needed --noconfirm "${missing[@]}"
            PACMAN_SYNCED=1
        else
            sudo pacman -S --needed --noconfirm "${missing[@]}"
        fi
    else
        echo "  All listed pacman packages are already installed."
    fi
}

# Authenticate sudo up-front only when needed
NEEDS_SUDO=1
if [[ -n "$TARGET_STEP" ]]; then
    case "${TARGET_STEP,,}" in
        00|backup|03|quickshell|04|dotfiles|05|nvim|06|assets|07|scripts)
            NEEDS_SUDO=0
            ;;
    esac
fi
if [[ $SKIP_DEPS -eq 1 && -z "$TARGET_STEP" && $SKIP_ZSH -eq 1 ]]; then
    NEEDS_SUDO=0
fi

SUDO_KEEPALIVE_PID=""
cleanup_sudo() {
    if [[ -n "$SUDO_KEEPALIVE_PID" ]]; then
        kill "$SUDO_KEEPALIVE_PID" 2>/dev/null || true
    fi
}
trap cleanup_sudo EXIT

if [[ $DRY_RUN -eq 0 && $NEEDS_SUDO -eq 1 ]] && command -v sudo >/dev/null 2>&1; then
    if [[ $SKIP_DEPS -eq 0 || "${TARGET_STEP,,}" == "01" || "${TARGET_STEP,,}" == "deps" || "${TARGET_STEP,,}" == "02" || "${TARGET_STEP,,}" == "fonts" || "${TARGET_STEP,,}" == "08" || "${TARGET_STEP,,}" == "zsh" ]]; then
        echo "==> Authenticating administrative privileges..."
        sudo -v
        while true; do
            sudo -n true
            sleep 60
            kill -0 "$$" || exit
        done 2>/dev/null &
        SUDO_KEEPALIVE_PID=$!
    fi
fi

# ------------------------------------------------------------------------------
# Stage 00: Backup Existing User Configurations
# ------------------------------------------------------------------------------
step_backup() {
    echo "==> [00-backup] Checking pre-existing user configurations..."
    local timestamp backup_dir count=0
    timestamp="$(date +%Y%m%d_%H%M%S)"
    backup_dir="${BACKUP_DIR:-$CONFIG_HOME/mirai_backup_${timestamp}}"

    local targets=(
        "$CONFIG_HOME/hypr"
        "$CONFIG_HOME/kitty"
        "$CONFIG_HOME/nvim"
        "$CONFIG_HOME/quickshell"
        "$CONFIG_HOME/zsh"
        "$CONFIG_HOME/btop"
        "$CONFIG_HOME/themes"
        "$CONFIG_HOME/VSCodium/User/settings.json"
        "$CONFIG_HOME/Antigravity IDE/User/settings.json"
        "$CONFIG_HOME/mimeapps.list"
        "$CONFIG_HOME/gtk-3.0/bookmarks"
        "$MIRAI_DATA_DIR"
        "$HOME/.zshrc"
    )

    if [[ $DRY_RUN -eq 1 ]]; then
        echo "[DRY-RUN] Would back up existing configs (if present) to $backup_dir"
        return 0
    fi

    local target rel_path dest_path
    for target in "${targets[@]}"; do
        if [[ -e "$target" || -L "$target" ]]; then
            mkdir -p "$backup_dir"
            rel_path="${target#"$HOME"/}"
            dest_path="$backup_dir/$rel_path"
            mkdir -p "$(dirname "$dest_path")"
            cp -a "$target" "$dest_path"
            echo "  Backed up: $target -> $dest_path"
            ((count++)) || true
        fi
    done

    if ((count > 0)); then
        export BACKUP_DIR="$backup_dir"
        echo "  Backed up $count items to $backup_dir"
    else
        echo "  No pre-existing target configurations found."
    fi
}

# ------------------------------------------------------------------------------
# Stage 01: Core Dependencies, AUR Packages & System Services
# ------------------------------------------------------------------------------
step_deps() {
    echo "==> [01-deps] Auditing and installing Arch Linux packages & services..."
    if [[ $SKIP_DEPS -eq 1 ]]; then
        echo "  --skip-deps set; skipping package installation."
        return 0
    fi

    if [[ $DRY_RUN -eq 1 ]]; then
        echo "[DRY-RUN] Would install pacman packages: ${CORE_PACMAN_PKGS[*]}"
        echo "[DRY-RUN] Would ensure yay/paru and install AUR packages: ${REQUIRED_AUR_PKGS[*]} ${OPTIONAL_AUR_PKGS[*]}"
        echo "[DRY-RUN] Would enable bluetooth, NetworkManager, power-profiles-daemon, sddm, pipewire and mask hyprpolkitagent.service"
        return 0
    fi

    install_pacman_list "${CORE_PACMAN_PKGS[@]}"

    local aur_helper
    aur_helper="$(ensure_aur_helper)"

    if ! command -v quickshell >/dev/null 2>&1 && ! command -v qs >/dev/null 2>&1; then
        if [[ -n "$aur_helper" ]]; then
            echo "  Installing quickshell-git via $aur_helper..."
            "$aur_helper" -S --needed --noconfirm quickshell-git || \
            "$aur_helper" -S --needed --noconfirm quickshell || \
            sudo pacman -S --needed --noconfirm quickshell
        elif pacman -Si quickshell >/dev/null 2>&1; then
            sudo pacman -S --needed --noconfirm quickshell
        else
            echo "Warning: No AUR helper available to install quickshell-git." >&2
        fi
    fi

    if [[ -n "$aur_helper" ]]; then
        local pkg
        for pkg in "${REQUIRED_AUR_PKGS[@]}"; do
            [[ "$pkg" == "quickshell-git" ]] && continue
            if ! pacman -Qi "$pkg" >/dev/null 2>&1; then
                echo "  Installing AUR package: $pkg"
                "$aur_helper" -S --needed --noconfirm "$pkg" || echo "  Warning: Failed to install $pkg" >&2
            fi
        done
        for pkg in "${OPTIONAL_AUR_PKGS[@]}"; do
            if ! pacman -Qi "$pkg" >/dev/null 2>&1; then
                echo "  Installing companion AUR package: $pkg"
                "$aur_helper" -S --needed --noconfirm "$pkg" || echo "  (Skipping optional AUR package $pkg)"
            fi
        done
    fi

    echo "  Enabling system services..."
    sudo systemctl enable --now bluetooth NetworkManager power-profiles-daemon 2>/dev/null || \
        sudo systemctl enable bluetooth NetworkManager power-profiles-daemon 2>/dev/null || true
    if command -v sddm >/dev/null 2>&1 || pacman -Qi sddm >/dev/null 2>&1; then
        sudo systemctl enable sddm 2>/dev/null || true
    fi

    echo "  Enabling user audio services and masking hyprpolkitagent..."
    systemctl --user enable --now pipewire pipewire-pulse wireplumber 2>/dev/null || \
        systemctl --user enable pipewire pipewire-pulse wireplumber 2>/dev/null || true
    systemctl --user mask hyprpolkitagent.service 2>/dev/null || true

    local hook_src="$REPO_ROOT/assets/pacman/99-mirai-pkg-sync.hook"
    local hook_dest="/etc/pacman.d/hooks/99-mirai-pkg-sync.hook"
    if [[ -f "$hook_src" ]] && command -v sudo >/dev/null 2>&1 && sudo -n true 2>/dev/null; then
        sudo install -Dm644 "$hook_src" "$hook_dest" 2>/dev/null || true
        echo "  Installed pacman sync hook to $hook_dest"
    fi
}

# ------------------------------------------------------------------------------
# Stage 02: Fonts & Local Icon Theme Indexes
# ------------------------------------------------------------------------------
step_fonts() {
    echo "==> [02-fonts] Setting up fonts and icon indexes..."
    local user_font_dir="$DATA_HOME/fonts"

    if [[ $DRY_RUN -eq 1 ]]; then
        echo "[DRY-RUN] Would verify font packages (${FONT_PACMAN_PKGS[*]} ttf-rubik-vf), ensure MaterialSymbolsRounded.ttf & Deutschlander in $user_font_dir, and rebuild font cache"
        return 0
    fi

    mkdir -p "$user_font_dir"

    if [[ $SKIP_DEPS -eq 0 ]]; then
        install_pacman_list "${FONT_PACMAN_PKGS[@]}"
        local aur_helper
        aur_helper="$(detect_aur_helper)"
        if [[ -n "$aur_helper" ]] && ! pacman -Qi ttf-rubik-vf >/dev/null 2>&1; then
            "$aur_helper" -S --needed --noconfirm ttf-rubik-vf 2>/dev/null || echo "  (Skipping AUR font ttf-rubik-vf)"
        fi
    fi

    if [[ ! -f "$user_font_dir/MaterialSymbolsRounded.ttf" ]]; then
        echo "  Setting up MaterialSymbolsRounded.ttf..."
        local sys_sym_font
        sys_sym_font="$(find /usr/share/fonts -iname '*material*symbols*rounded*.ttf' 2>/dev/null | head -n1 || true)"
        if [[ -n "$sys_sym_font" && -f "$sys_sym_font" ]]; then
            cp -f "$sys_sym_font" "$user_font_dir/MaterialSymbolsRounded.ttf"
            echo "  Copied Material Symbols from $sys_sym_font"
        else
            local tmp_sym_dir
            tmp_sym_dir="$(mktemp -d /tmp/font-sym.XXXXXX)"
            if curl -fsSL -o "$tmp_sym_dir/MaterialSymbolsRounded.ttf" \
                "https://github.com/google/material-design-icons/raw/master/variablefont/MaterialSymbolsRounded%5BFILL%2CGRAD%2Copsz%2Cwght%5D.ttf" 2>/dev/null; then
                cp -f "$tmp_sym_dir/MaterialSymbolsRounded.ttf" "$user_font_dir/MaterialSymbolsRounded.ttf"
                echo "  Downloaded MaterialSymbolsRounded.ttf to $user_font_dir"
            fi
            rm -rf "$tmp_sym_dir"
        fi
    else
        echo "  MaterialSymbolsRounded.ttf already present in $user_font_dir"
    fi

    # Hyprlock display font: Deutschlander
    local has_deutsch=0
    if command -v fc-list >/dev/null 2>&1 && fc-list : family 2>/dev/null | tr ',' '\n' | grep -Fxi -- "Deutschlander" >/dev/null 2>&1; then
        has_deutsch=1
    fi
    if [[ $has_deutsch -eq 0 ]]; then
        echo "  Fetching Deutschlander font for hyprlock..."
        local tmp_dl_dir
        tmp_dl_dir="$(mktemp -d /tmp/font-dl.XXXXXX)"
        if curl -fsSL -o "$tmp_dl_dir/deutschlander.zip" "https://dl.dafont.com/dl/?f=deutschlander" 2>/dev/null; then
            if unzip -q "$tmp_dl_dir/deutschlander.zip" -d "$tmp_dl_dir/out" 2>/dev/null; then
                find "$tmp_dl_dir/out" -type f \( -iname '*.ttf' -o -iname '*.otf' \) -exec cp -f {} "$user_font_dir/" \;
                echo "  Installed Deutschlander to $user_font_dir"
            fi
        fi
        rm -rf "$tmp_dl_dir"
    else
        echo "  Deutschlander font is already present."
    fi

    if [[ -d "$REPO_ROOT/fonts" ]]; then
        find "$REPO_ROOT/fonts" -type f \( -iname '*.ttf' -o -iname '*.otf' \) -exec cp -f {} "$user_font_dir/" \;
    fi

    mkdir -p "$DATA_HOME/icons/hicolor"
    if [[ ! -f "$DATA_HOME/icons/hicolor/index.theme" && -f "/usr/share/icons/hicolor/index.theme" ]]; then
        cp -f "/usr/share/icons/hicolor/index.theme" "$DATA_HOME/icons/hicolor/index.theme" 2>/dev/null || true
    fi
    if command -v gtk-update-icon-cache >/dev/null 2>&1; then
        gtk-update-icon-cache -f "$DATA_HOME/icons/hicolor" >/dev/null 2>&1 || true
    fi

    fc-cache -f "$user_font_dir" 2>/dev/null || true
    fc-cache -f 2>/dev/null || true
}

# ------------------------------------------------------------------------------
# Stage 03: Compile C Helpers & Deploy Mirai Quickshell Shell
# ------------------------------------------------------------------------------
step_quickshell() {
    echo "==> [03-quickshell] Building C daemons and deploying Quickshell QML files..."
    local lock_src="$REPO_ROOT/src/mirai-lockstate-monitor.c"
    local lock_bin="$BIN_DIR/mirai-lockstate-monitor"
    local bt_src="$REPO_ROOT/src/mirai-bluetooth-agent.c"
    local bt_bin="$BIN_DIR/mirai-bluetooth-agent"

    if [[ $DRY_RUN -eq 1 ]]; then
        echo "[DRY-RUN] Would compile $lock_src & $bt_src into $BIN_DIR and deploy $REPO_ROOT/quickshell/* to $MIRAI_QML_DIR/"
        return 0
    fi

    mkdir -p "$BIN_DIR" "$MIRAI_STATE_DIR" "$MIRAI_QML_DIR"

    if [[ -f "$lock_src" ]]; then
        gcc -O2 "$lock_src" -o "$lock_bin"
        chmod +x "$lock_bin"
        echo "  Compiled $lock_bin"
    fi
    if [[ -f "$bt_src" ]]; then
        gcc -O2 "$bt_src" -lsystemd -o "$bt_bin"
        chmod +x "$bt_bin"
        echo "  Compiled $bt_bin"
    fi

    rm -rf "$MIRAI_QML_DIR"
    mkdir -p "$MIRAI_QML_DIR"
    cp -r "$REPO_ROOT/quickshell/"* "$MIRAI_QML_DIR/"
    echo "  Deployed Quickshell QML runtime to $MIRAI_QML_DIR"
}

# ------------------------------------------------------------------------------
# Stage 04: Deploy Configuration Suites (No GTK3/4 CSS or live reload)
# ------------------------------------------------------------------------------
step_dotfiles() {
    echo "==> [04-dotfiles] Deploying Hyprland stubs, Kitty, Zsh, VSCodium & Antigravity configs..."
    local hypr_lua_stub="$HYPR_STUB_DIR/hyprland.lua"
    local hyprlock_stub="$HYPR_STUB_DIR/hyprlock.conf"

    if [[ $DRY_RUN -eq 1 ]]; then
        echo "[DRY-RUN] Would deploy hypr/ to $MIRAI_HYPR_DIR and ensure MIRAI-MANAGED-STUB files at $HYPR_STUB_DIR"
        echo "[DRY-RUN] Would deploy kitty/ to $CONFIG_HOME/kitty/, zsh/ to $CONFIG_HOME/zsh/ & $MIRAI_ZSH_DIR/"
        echo "[DRY-RUN] Would deploy VSCodium & Antigravity IDE settings and sync extensions if present"
        return 0
    fi

    # 1. Mirai Hyprland Lua suite + minimal entry stubs (existing Mirai logic untouched)
    rm -rf "$MIRAI_HYPR_DIR"
    mkdir -p "$MIRAI_HYPR_DIR"
    cp -rf "$REPO_ROOT/hypr/." "$MIRAI_HYPR_DIR/"
    find "$MIRAI_HYPR_DIR" -type d -exec chmod 755 {} +
    find "$MIRAI_HYPR_DIR" -type f -exec chmod 644 {} +

    local has_lua_stub=0 has_lock_stub=0 needs_migration=0
    if [[ -f "$hypr_lua_stub" ]] && grep -q "MIRAI-MANAGED-STUB" "$hypr_lua_stub" 2>/dev/null; then
        has_lua_stub=1
    fi
    if [[ -f "$hyprlock_stub" ]] && grep -q "MIRAI-MANAGED-STUB" "$hyprlock_stub" 2>/dev/null; then
        has_lock_stub=1
    fi
    if [[ $has_lua_stub -eq 0 || $has_lock_stub -eq 0 \
          || -d "$HYPR_STUB_DIR/keybinds" || -d "$HYPR_STUB_DIR/modules" \
          || -f "$HYPR_STUB_DIR/.luarc.json" || -d "$HYPR_STUB_DIR/.vscode" \
          || -f "$HYPR_STUB_DIR/mirai.lua" ]]; then
        needs_migration=1
    fi

    if [[ -d "$HYPR_STUB_DIR" && $needs_migration -eq 1 ]]; then
        local hypr_backup="$MIRAI_STATE_DIR/backups/hypr_$(date +%Y%m%d_%H%M%S)"
        mkdir -p "$hypr_backup"
        cp -a "$HYPR_STUB_DIR/." "$hypr_backup/" 2>/dev/null || true
        echo "  Backed up existing non-stub Hyprland config to $hypr_backup"
    fi

    mkdir -p "$HYPR_STUB_DIR"
    rm -rf "$HYPR_STUB_DIR/keybinds" "$HYPR_STUB_DIR/modules" \
           "$HYPR_STUB_DIR/.luarc.json" "$HYPR_STUB_DIR/.vscode" \
           "$HYPR_STUB_DIR/mirai.lua" 2>/dev/null || true

    if [[ $has_lua_stub -eq 0 ]]; then
        cat <<'EOF' > "$hypr_lua_stub"
-- MIRAI-MANAGED-STUB (core config lives in ~/.local/share/mirai/hypr/)
local mirai_hypr = (os.getenv("XDG_DATA_HOME") or (os.getenv("HOME") .. "/.local/share")) .. "/mirai/hypr"
package.path = mirai_hypr .. "/?.lua;" .. mirai_hypr .. "/?/init.lua;" .. package.path
dofile(mirai_hypr .. "/hyprland.lua")

-- ── Personal Hyprland Overrides (preserved across `mirai update`) ──
EOF
        chmod 644 "$hypr_lua_stub"
        echo "  Created minimal Hyprland entry stub at $hypr_lua_stub"
    fi

    if [[ $has_lock_stub -eq 0 ]]; then
        cat <<'EOF' > "$hyprlock_stub"
# MIRAI-MANAGED-STUB (core config lives in ~/.local/share/mirai/hypr/hyprlock.conf)
source = ~/.local/share/mirai/hypr/hyprlock.conf
EOF
        chmod 644 "$hyprlock_stub"
        echo "  Created minimal Hyprlock entry stub at $hyprlock_stub"
    fi

    # 2. Kitty terminal configuration
    if [[ -d "$REPO_ROOT/kitty" && -n "$(ls -A "$REPO_ROOT/kitty" 2>/dev/null)" ]]; then
        mkdir -p "$CONFIG_HOME/kitty"
        cp -rf "$REPO_ROOT/kitty/." "$CONFIG_HOME/kitty/"
        chmod 644 "$CONFIG_HOME/kitty/"* 2>/dev/null || true
        echo "  Deployed Kitty configuration to $CONFIG_HOME/kitty"
    fi

    # 3. Zsh modules (~/.config/zsh and ~/.local/share/mirai/zsh)
    if [[ -d "$REPO_ROOT/zsh" && -n "$(ls -A "$REPO_ROOT/zsh" 2>/dev/null)" ]]; then
        rm -rf "$MIRAI_ZSH_DIR"
        mkdir -p "$MIRAI_ZSH_DIR" "$CONFIG_HOME/zsh"
        cp -rf "$REPO_ROOT/zsh/." "$MIRAI_ZSH_DIR/"
        cp -rf "$REPO_ROOT/zsh/." "$CONFIG_HOME/zsh/"
        find "$MIRAI_ZSH_DIR" "$CONFIG_HOME/zsh" -type d -exec chmod 755 {} +
        find "$MIRAI_ZSH_DIR" "$CONFIG_HOME/zsh" -type f -exec chmod 644 {} +
        echo "  Deployed Zsh configurations to $MIRAI_ZSH_DIR and $CONFIG_HOME/zsh"
    fi

    # 4. VSCodium & Antigravity IDE User settings + extension sync
    local vscodium_settings="$REPO_ROOT/assets/vscodium/settings.json"
    if [[ -f "$vscodium_settings" ]]; then
        mkdir -p "$CONFIG_HOME/VSCodium/User"
        cp -f "$vscodium_settings" "$CONFIG_HOME/VSCodium/User/settings.json"
        echo "  Deployed VSCodium user settings"

        local antigravity_settings="$REPO_ROOT/assets/antigravity/settings.json"
        [[ -f "$antigravity_settings" ]] || antigravity_settings="$vscodium_settings"
        if command -v antigravity-ide >/dev/null 2>&1 || [[ -d "$CONFIG_HOME/Antigravity IDE" ]]; then
            mkdir -p "$CONFIG_HOME/Antigravity IDE/User"
            cp -f "$antigravity_settings" "$CONFIG_HOME/Antigravity IDE/User/settings.json"
            echo "  Deployed Antigravity IDE user settings"
        fi
    fi

    if [[ -d "$HOME/.vscode-oss/extensions" ]] && (command -v antigravity-ide >/dev/null 2>&1 || [[ -d "$CONFIG_HOME/Antigravity IDE" ]]); then
        mkdir -p "$HOME/.antigravity-ide/extensions"
        cp -r --update=none "$HOME/.vscode-oss/extensions/"* "$HOME/.antigravity-ide/extensions/" 2>/dev/null || true
        if [[ -f "$HOME/.vscode-oss/extensions/extensions.json" ]]; then
            sed 's|/\.vscode-oss/extensions|/\.antigravity-ide/extensions|g' \
                "$HOME/.vscode-oss/extensions/extensions.json" > "$HOME/.antigravity-ide/extensions/extensions.json" 2>/dev/null || true
        fi
        echo "  Synced VSCodium extensions to Antigravity IDE"
    fi
}

# ------------------------------------------------------------------------------
# Stage 05: Neovim Configuration & Headless Plugin Sync
# ------------------------------------------------------------------------------
step_nvim() {
    echo "==> [05-nvim] Configuring Neovim and syncing Lazy.nvim plugins..."
    local nvim_dir="$CONFIG_HOME/nvim"
    local lazy_dir="$DATA_HOME/nvim/lazy/lazy.nvim"

    if [[ $DRY_RUN -eq 1 ]]; then
        echo "[DRY-RUN] Would deploy $REPO_ROOT/nvim/ to $nvim_dir, bootstrap lazy.nvim, and run headless plugin sync"
        return 0
    fi

    if [[ $SKIP_DEPS -eq 0 ]]; then
        install_pacman_list neovim gcc make ripgrep fd git tar unzip curl
    fi

    if [[ -d "$REPO_ROOT/nvim" && -n "$(ls -A "$REPO_ROOT/nvim" 2>/dev/null)" ]]; then
        mkdir -p "$nvim_dir"
        cp -rf "$REPO_ROOT/nvim/." "$nvim_dir/"
        echo "  Deployed Neovim configuration to $nvim_dir"
    elif [[ ! -f "$nvim_dir/init.lua" ]]; then
        git clone --depth=1 https://github.com/LazyVim/starter "$nvim_dir" 2>/dev/null || true
        rm -rf "$nvim_dir/.git"
    fi

    if [[ ! -d "$lazy_dir" ]]; then
        mkdir -p "$(dirname "$lazy_dir")"
        git clone --filter=blob:none --branch=stable https://github.com/folke/lazy.nvim.git "$lazy_dir" 2>/dev/null || true
    fi

    if command -v nvim >/dev/null 2>&1 && [[ -f "$nvim_dir/init.lua" ]]; then
        echo "  Running headless Lazy.nvim sync..."
        timeout 120 nvim --headless "+Lazy! sync" +qa 2>/dev/null || \
        timeout 120 nvim --headless "+Lazy! restore" +qa 2>/dev/null || true
    fi
}

# ------------------------------------------------------------------------------
# Stage 06: Themes, Wallpapers, XDG Media Defaults & Mirai .config.json
# ------------------------------------------------------------------------------
configure_nautilus_bookmarks() {
    local dl_dir="$HOME/Downloads"
    local doc_dir="$HOME/Documents"
    local music_dir="$HOME/Music"
    local pic_dir="$HOME/Pictures"

    if [[ -f "$CONFIG_HOME/user-dirs.dirs" ]]; then
        # shellcheck disable=SC1090
        source "$CONFIG_HOME/user-dirs.dirs" 2>/dev/null || true
        dl_dir="${XDG_DOWNLOAD_DIR:-$dl_dir}"
        doc_dir="${XDG_DOCUMENTS_DIR:-$doc_dir}"
        music_dir="${XDG_MUSIC_DIR:-$music_dir}"
        pic_dir="${XDG_PICTURES_DIR:-$pic_dir}"
    fi

    mkdir -p "$dl_dir" "$doc_dir" "$music_dir" "$pic_dir" "$CONFIG_HOME/gtk-3.0"
    local bookmarks_file="$CONFIG_HOME/gtk-3.0/bookmarks"

    python3 - "$bookmarks_file" "$dl_dir" "$doc_dir" "$music_dir" "$pic_dir" <<'PYEOF'
import sys
from pathlib import Path

bookmarks_path = Path(sys.argv[1])
wanted = [
    (Path(sys.argv[2]).as_uri(), "Downloads"),
    (Path(sys.argv[3]).as_uri(), "Documents"),
    (Path(sys.argv[4]).as_uri(), "Music"),
    (Path(sys.argv[5]).as_uri(), "Pictures"),
]

existing_lines = []
if bookmarks_path.is_file():
    existing_lines = bookmarks_path.read_text(encoding="utf-8", errors="replace").splitlines()

wanted_uris = {uri for uri, _ in wanted}
extra = []
for raw in existing_lines:
    line = raw.strip()
    if not line:
        continue
    uri = line.split()[0]
    if uri not in wanted_uris:
        extra.append(line)

merged = [f"{uri} {label}" for uri, label in wanted] + extra
bookmarks_path.write_text("\n".join(merged) + "\n", encoding="utf-8")
PYEOF
    echo "  Configured Nautilus XDG bookmarks in $bookmarks_file"
}

configure_default_mimeapps() {
    local mimeapps_file="$CONFIG_HOME/mimeapps.list"
    mkdir -p "$CONFIG_HOME"

    python3 - "$mimeapps_file" <<'PYEOF'
import configparser
import sys
from pathlib import Path

mimeapps_path = Path(sys.argv[1])

def read_desktop_mimes(desktop_path: Path) -> list[str]:
    if not desktop_path.is_file():
        return []
    for line in desktop_path.read_text(encoding="utf-8", errors="replace").splitlines():
        if line.startswith("MimeType="):
            return [m.strip() for m in line.split("=", 1)[1].split(";") if m.strip()]
    return []

img_mimes = list(dict.fromkeys([
    "image/png", "image/x-png", "image/jpeg", "image/jpg", "image/pjpeg",
    "image/webp", "image/gif", "image/bmp", "image/x-bmp", "image/svg+xml",
    "image/tiff", "image/tiff-fx", "image/avif", "image/heif", "image/jxl",
    "image/qoi", "image/x-farbfeld", "image/x-icon",
    *read_desktop_mimes(Path("/usr/share/applications/imv.desktop")),
]))

media_mimes = list(dict.fromkeys([
    "video/mp4", "application/x-extension-mp4", "video/x-matroska", "video/mkv",
    "video/webm", "video/avi", "video/x-msvideo", "video/vnd.avi", "video/quicktime",
    "video/mpeg", "video/ogg", "video/x-flv", "video/flv", "video/3gpp",
    "video/x-ms-wmv", "video/mp2t", "audio/mpeg", "audio/mp3", "audio/x-mp3",
    "audio/flac", "audio/ogg", "audio/opus", "audio/wav", "audio/x-wav",
    "audio/aac", "audio/x-aac", "audio/m4a", "audio/x-m4a", "audio/mp4",
    "audio/webm", "audio/x-matroska", "application/ogg", "application/x-ogg",
    "application/x-matroska",
    *read_desktop_mimes(Path("/usr/share/applications/mpv.desktop")),
]))

cfg = configparser.RawConfigParser(interpolation=None)
cfg.optionxform = str
if mimeapps_path.is_file():
    cfg.read(mimeapps_path, encoding="utf-8")

for sec in ("Default Applications", "Added Associations"):
    if not cfg.has_section(sec):
        cfg.add_section(sec)

def assign_default(mime_type: str, desktop_id: str):
    cfg.set("Default Applications", mime_type, desktop_id)
    prev = cfg.get("Added Associations", mime_type, fallback="")
    items = [p for p in prev.split(";") if p.strip()]
    ordered = [desktop_id] + [p for p in items if p != desktop_id]
    cfg.set("Added Associations", mime_type, ";".join(ordered) + ";")

for m in img_mimes:
    assign_default(m, "imv.desktop")
for m in media_mimes:
    assign_default(m, "mpv.desktop")

with open(mimeapps_path, "w", encoding="utf-8") as f:
    cfg.write(f, space_around_delimiters=False)
PYEOF
    echo "  Set default image viewer (imv) and video/media player (mpv) in $mimeapps_file"
}

step_assets() {
    echo "==> [06-assets] Deploying themes, wallpapers, XDG bookmarks, media defaults & configs..."
    local themes_dest="$CONFIG_HOME/themes"
    local bg_dest="$HOME/Pictures/Background"
    local wallpaper_share="$DATA_HOME/wallpapers"
    local config_file="$MIRAI_DATA_DIR/.config.json"

    if [[ $DRY_RUN -eq 1 ]]; then
        echo "[DRY-RUN] Would deploy themes/ to $themes_dest, wallpapers to $bg_dest, compile themes via mirai-theme-apply --all --setup, set Nautilus bookmarks & imv/mpv defaults, and initialize $config_file"
        return 0
    fi

    if command -v xdg-user-dirs-update >/dev/null 2>&1; then
        xdg-user-dirs-update 2>/dev/null || true
    fi
    mkdir -p "$HOME/Pictures" "$DATA_HOME" "$CONFIG_HOME" "$themes_dest"
    configure_nautilus_bookmarks
    configure_default_mimeapps

    if [[ -d "$REPO_ROOT/themes" ]]; then
        cp -rf "$REPO_ROOT/themes/." "$themes_dest/"
        echo "  Deployed themes to $themes_dest"

        mkdir -p "$bg_dest" "$wallpaper_share"
        shopt -s nullglob
        local t_dir
        for t_dir in "$REPO_ROOT/themes/"*/backgrounds; do
            [[ -d "$t_dir" ]] || continue
            cp -r --update=none "$t_dir/"* "$bg_dest/" 2>/dev/null || true
            cp -r --update=none "$t_dir/"* "$wallpaper_share/" 2>/dev/null || true
        done
        shopt -u nullglob
    fi

    if [[ ! -L "$themes_dest/current" && ! -e "$themes_dest/current" ]]; then
        local t
        for t in gruvbox kanagawa tokyo-night catppuccin everforest nord; do
            if [[ -d "$themes_dest/$t" ]]; then
                ln -sfn "$themes_dest/$t" "$themes_dest/current"
                echo "  Initialized ~/.config/themes/current -> $t"
                break
            fi
        done
    fi

    local apply_bin=""
    if [[ -x "$BIN_DIR/mirai-theme-apply" ]]; then
        apply_bin="$BIN_DIR/mirai-theme-apply"
    elif [[ -x "$REPO_ROOT/bin/mirai-theme-apply" ]]; then
        apply_bin="$REPO_ROOT/bin/mirai-theme-apply"
    fi

    if [[ -n "$apply_bin" ]]; then
        "$apply_bin" --all 2>/dev/null || true
        "$apply_bin" --setup 2>/dev/null || true
        echo "  Compiled theme configs and linked Kitty & btop themes."
    fi

    if [[ ! -f "$config_file" ]]; then
        mkdir -p "$MIRAI_DATA_DIR"
        cat <<'EOF' > "$config_file"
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
    "polkitInput": false,
    "powerSwitch": false,
    "themeCard": false,
    "wallpaperCard": true
  }
}
EOF
        local default_wp=""
        if [[ -L "$themes_dest/current/default.png" || -f "$themes_dest/current/default.png" ]]; then
            default_wp="$(readlink -f "$themes_dest/current/default.png" 2>/dev/null || echo "$themes_dest/current/default.png")"
        fi
        if [[ -n "$default_wp" && -f "$default_wp" ]] && command -v jq >/dev/null 2>&1; then
            local tmp_cfg="${config_file}.tmp.$$"
            jq --arg wp "$default_wp" '.appearance.wallpaper = $wp' "$config_file" > "$tmp_cfg" && mv -f "$tmp_cfg" "$config_file"
        fi
        echo "  Created default user configuration at $config_file"
    else
        echo "  Existing user configuration preserved at $config_file"
    fi

    find "$themes_dest" -type f -exec chmod 644 {} + 2>/dev/null || true
    find "$themes_dest" -type d -exec chmod 755 {} + 2>/dev/null || true
}

# ------------------------------------------------------------------------------
# Stage 07: Install Scripts, Desktop Entry, Repo Path & PATH Configuration
# ------------------------------------------------------------------------------
step_scripts() {
    echo "==> [07-scripts] Deploying Mirai scripts, PATH integration & desktop entry..."
    local apps_dir="$DATA_HOME/applications"
    local settings_desktop="$apps_dir/mirai-settings.desktop"
    local pkg_desktop="$apps_dir/mirai-pkg.desktop"

    if [[ $DRY_RUN -eq 1 ]]; then
        echo "[DRY-RUN] Would deploy $REPO_ROOT/bin/* to $BIN_DIR, create desktop entries, record repo-path, and ensure ~/.local/bin PATH"
        return 0
    fi

    mkdir -p "$BIN_DIR" "$apps_dir" "$MIRAI_STATE_DIR"

    local f base
    for f in "$REPO_ROOT/bin/"*; do
        [[ -f "$f" ]] || continue
        base="$(basename "$f")"
        [[ "$base" == "install.sh" ]] && continue
        cp -f "$f" "$BIN_DIR/$base"
        chmod +x "$BIN_DIR/$base"
    done

    if command -v sudo >/dev/null 2>&1 && sudo -n true 2>/dev/null; then
        sudo mkdir -p /usr/local/bin
        for f in "$REPO_ROOT/bin/"*; do
            [[ -f "$f" ]] || continue
            base="$(basename "$f")"
            [[ "$base" == "install.sh" ]] && continue
            sudo ln -sf "$BIN_DIR/$base" "/usr/local/bin/$base" 2>/dev/null || true
        done
        sudo tee /etc/profile.d/mirai-path.sh >/dev/null <<'EOF'
if [[ ":$PATH:" != *":$HOME/.local/bin:"* ]]; then
    export PATH="$HOME/.local/bin:$PATH"
fi
EOF
        sudo chmod 644 /etc/profile.d/mirai-path.sh 2>/dev/null || true
    fi

    local rc path_snippet
    path_snippet='
# Mirai CLI & helper scripts
if [[ ":$PATH:" != *":$HOME/.local/bin:"* ]]; then
    export PATH="$HOME/.local/bin:$PATH"
fi'
    for rc in "$HOME/.bashrc" "$HOME/.bash_profile" "$HOME/.zshrc" "$HOME/.profile"; do
        if [[ -f "$rc" ]] && ! grep -q 'HOME/.local/bin' "$rc"; then
            printf '%s\n' "$path_snippet" >> "$rc"
        fi
    done

    cat <<'EOF' > "$settings_desktop"
[Desktop Entry]
Type=Application
Name=Mirai Settings
GenericName=Desktop Settings
Comment=Configure Mirai appearance, network, bluetooth, audio, displays, and system
Exec=mirai settings open
Icon=preferences-system
Terminal=false
Categories=Settings;DesktopSettings;System;
Keywords=settings;preferences;theme;wallpaper;wifi;bluetooth;audio;display;bar;pill;
StartupNotify=false
EOF
    cat <<'EOF' > "$pkg_desktop"
[Desktop Entry]
Type=Application
Name=Mirai App Installer
GenericName=Package Manager
Comment=Search, inspect, install, and remove Arch Linux & AUR packages
Exec=mirai pkg open
Icon=system-software-install
Terminal=false
Categories=System;PackageManager;
Keywords=packages;install;uninstall;app;store;arch;aur;pacman;yay;
StartupNotify=false
EOF
    update-desktop-database "$apps_dir" 2>/dev/null || true
    "$BIN_DIR/mirai-icon-cache" 2>/dev/null || true
    touch /tmp/mirai-pkg-stamp 2>/dev/null || true

    echo "$REPO_ROOT" > "$MIRAI_STATE_DIR/repo-path"
    echo "  Scripts installed to $BIN_DIR and repo path saved."
}

# ------------------------------------------------------------------------------
# Stage 08: Zsh Plugins, ~/.zshrc & Default Login Shell
# ------------------------------------------------------------------------------
step_zsh() {
    echo "==> [08-zsh] Configuring Zsh shell, plugins & default login shell..."
    local zsh_path="/usr/bin/zsh"
    local zshrc_target="$HOME/.zshrc"
    local zshrc_template="$REPO_ROOT/zsh/.zshrc"

    if [[ $DRY_RUN -eq 1 ]]; then
        echo "[DRY-RUN] Would verify zsh packages, register $zsh_path in /etc/shells, write $zshrc_target from $zshrc_template, and set default shell"
        return 0
    fi

    if [[ $SKIP_DEPS -eq 0 ]]; then
        install_pacman_list zsh zoxide zsh-autosuggestions zsh-syntax-highlighting
    fi

    if [[ -x "$zsh_path" ]] && ! grep -Fxq "$zsh_path" /etc/shells 2>/dev/null; then
        echo "$zsh_path" | sudo tee -a /etc/shells >/dev/null 2>&1 || true
    fi

    if [[ -f "$zshrc_template" ]]; then
        local needs_zshrc=0
        if [[ ! -f "$zshrc_target" || $FORCE -eq 1 ]]; then
            needs_zshrc=1
        elif ! grep -q "aliases\.zsh" "$zshrc_target" 2>/dev/null \
          || ! grep -q "functions\.zsh" "$zshrc_target" 2>/dev/null \
          || ! grep -q "mirai/zsh" "$zshrc_target" 2>/dev/null; then
            needs_zshrc=1
        fi

        if [[ $needs_zshrc -eq 1 ]]; then
            if [[ -f "$zshrc_target" ]]; then
                local zsh_backup_dir="$MIRAI_STATE_DIR/backups"
                mkdir -p "$zsh_backup_dir"
                cp -a "$zshrc_target" "$zsh_backup_dir/zshrc_$(date +%Y%m%d_%H%M%S)"
            fi
            cp -f "$zshrc_template" "$zshrc_target"
            chmod 644 "$zshrc_target"
            echo "  Configured $zshrc_target"
        else
            echo "  Existing Mirai $zshrc_target preserved (pass --force to overwrite)."
        fi
    fi

    if [[ -x "$zsh_path" ]]; then
        local cur_shell
        cur_shell="$(getent passwd "$USER" | cut -d: -f7 || true)"
        if [[ "$cur_shell" != "$zsh_path" ]]; then
            if command -v sudo >/dev/null 2>&1 && sudo -n true 2>/dev/null; then
                sudo usermod -s "$zsh_path" "$USER" 2>/dev/null || sudo chsh -s "$zsh_path" "$USER" 2>/dev/null || true
            else
                chsh -s "$zsh_path" 2>/dev/null || true
            fi
        fi
    fi
}

# ------------------------------------------------------------------------------
# Execution Orchestrator
# ------------------------------------------------------------------------------
if [[ -n "$TARGET_STEP" ]]; then
    case "${TARGET_STEP,,}" in
        00|backup)     step_backup ;;
        01|deps)       step_deps ;;
        02|fonts)      step_fonts ;;
        03|quickshell) step_quickshell ;;
        04|dotfiles)   step_dotfiles ;;
        05|nvim)       step_nvim ;;
        06|assets)     step_assets ;;
        07|scripts)    step_scripts ;;
        08|zsh)        step_zsh ;;
        *)
            echo "Error: Unknown step '$TARGET_STEP'." >&2
            usage
            exit 1
            ;;
    esac
else
    [[ $SKIP_BACKUP -eq 0 ]] && step_backup
    [[ $SKIP_DEPS -eq 0 ]]   && step_deps
    [[ $SKIP_FONTS -eq 0 ]]  && step_fonts
    step_quickshell
    step_dotfiles
    [[ $SKIP_NVIM -eq 0 ]]   && step_nvim
    step_assets
    step_scripts
    [[ $SKIP_ZSH -eq 0 ]]    && step_zsh
fi

if [[ $DRY_RUN -eq 0 ]] && command -v hyprctl >/dev/null 2>&1 && (pgrep -x Hyprland >/dev/null 2>&1 || [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]); then
    echo "==> Active Hyprland session detected: reloading configuration..."
    hyprctl reload >/dev/null 2>&1 || true
fi

echo "=============================================================================="
echo "                    Mirai Shell Installation Complete!                        "
echo "=============================================================================="
echo "  • Start Mirai:               mirai start"
echo "  • Settings shortcut:         SUPER + ,"
echo "  • Toggle bar visibility:     SUPER + B"
echo "  • Kitty / Nvim / Btop theme: ~/.config/themes/current"
echo "  • Update safely anytime:     mirai update"
echo ""
