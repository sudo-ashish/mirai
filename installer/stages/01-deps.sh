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
