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

if [[ $EUID -eq 0 && $DRY_RUN -eq 0 ]]; then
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

source "$REPO_ROOT/installer/packages.sh"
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
    echo "==> Authenticating administrative privileges..."
    sudo -v
    while true; do
        sudo -n true
        sleep 60
        kill -0 "$$" || exit
    done 2>/dev/null &
    SUDO_KEEPALIVE_PID=$!
fi


for stage in "$REPO_ROOT"/installer/stages/*.sh; do
    source "$stage"
done

deploy_runtime() {
    local group="$1"
    if [[ -z "$TARGET_STEP" ]]; then
        [[ "$group" == shell ]] || return 0
        group=all
    fi
    python3 "$REPO_ROOT/lib/deploy.py" "$group"
}

if (( ! DRY_RUN )); then
    mkdir -p "$MIRAI_STATE_DIR/logs"
    exec > >(tee -a "$MIRAI_STATE_DIR/logs/install.log") 2>&1
fi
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
