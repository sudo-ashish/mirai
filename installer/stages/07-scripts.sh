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

    deploy_runtime scripts

    local rc path_snippet
    path_snippet='
# Mirai CLI & helper scripts
case ":$PATH:" in
    *":${XDG_BIN_HOME:-$HOME/.local/bin}:"*) ;;
    *) export PATH="${XDG_BIN_HOME:-$HOME/.local/bin}:$PATH" ;;
esac'
    for rc in "$HOME/.bashrc" "$HOME/.bash_profile" "$HOME/.zshrc" "$HOME/.profile"; do
        if [[ -f "$rc" ]] && ! grep -q 'HOME/.local/bin' "$rc"; then
            printf '%s\n' "$path_snippet" >> "$rc"
        fi
    done

    cp -f "$REPO_ROOT/assets/applications/mirai-settings.desktop" "$settings_desktop"
    cp -f "$REPO_ROOT/assets/applications/mirai-pkg.desktop" "$pkg_desktop"
    chmod 644 "$settings_desktop" "$pkg_desktop"
    update-desktop-database "$apps_dir" 2>/dev/null || true
    touch /tmp/mirai-pkg-stamp 2>/dev/null || true

    echo "  Scripts installed to $BIN_DIR and repo path saved."
}
