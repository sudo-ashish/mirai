# ------------------------------------------------------------------------------
# Package Definitions (Aligned with QDeck without GTK3/4 live CSS reload)
# ------------------------------------------------------------------------------
FONT_PACMAN_PKGS=(
    ttf-jetbrains-mono-nerd
    ttf-material-symbols-variable
    ttf-material-icons
    noto-fonts
    noto-fonts-cjk
    noto-fonts-emoji
)

CORE_PACMAN_PKGS=(
    # Build tools & VCS
    base-devel python git curl wget unzip file jq desktop-file-utils
    # Wayland compositor, lock/idle, display manager & portals
    hyprland hyprlock hypridle sddm awww
    xdg-desktop-portal-hyprland xdg-desktop-portal-gtk xdg-utils xdg-user-dirs
    grim slurp libnotify nautilus wl-clipboard imv mpv imagemagick playerctl
    # Terminal, shell, editor & system tools
    kitty zsh zsh-autosuggestions zsh-syntax-highlighting
    btop eza fzf zoxide gum
    neovim make ripgrep fd tar
    # Fonts
    "${FONT_PACMAN_PKGS[@]}"
    # Audio, Bluetooth & hardware controls
    pipewire pipewire-pulse wireplumber pavucontrol
    bluez bluez-utils
    brightnessctl upower power-profiles-daemon networkmanager qrencode
    # Qt6 & Wayland runtime
    qt6-base qt6-declarative qt6-wayland qt6-svg qt6-5compat qt6-multimedia qt6-shadertools gcc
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
