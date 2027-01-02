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
    deploy_runtime dotfiles

    local has_lua_stub=0 has_lock_stub=0 needs_migration=0
    if [[ -f "$hypr_lua_stub" ]] && grep -q "MIRAI-MANAGED-STUB" "$hypr_lua_stub" 2>/dev/null; then
        has_lua_stub=1
    fi
    if [[ -f "$hyprlock_stub" ]] && grep -q "MIRAI-MANAGED-STUB" "$hyprlock_stub" 2>/dev/null; then
        has_lock_stub=1
    fi
    if [[ $has_lua_stub -eq 0 || $has_lock_stub -eq 0 ]]; then
        needs_migration=1
    fi

    if [[ -d "$HYPR_STUB_DIR" && $needs_migration -eq 1 ]]; then
        local hypr_backup="$MIRAI_STATE_DIR/backups/hypr_$(date +%Y%m%d_%H%M%S)"
        mkdir -p "$hypr_backup"
        cp -a "$HYPR_STUB_DIR/." "$hypr_backup/" || return 1
        echo "  Backed up existing non-stub Hyprland config to $hypr_backup"
    fi

    mkdir -p "$HYPR_STUB_DIR"
    # Preserve personal modules and editor settings. The stub loads managed code by absolute path.
    if [[ $has_lua_stub -eq 0 ]]; then
        [[ ! -L "$hypr_lua_stub" ]] || unlink "$hypr_lua_stub"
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
        [[ ! -L "$hyprlock_stub" ]] || unlink "$hyprlock_stub"
        cat <<EOF > "$hyprlock_stub"
# MIRAI-MANAGED-STUB (core config lives in ~/.local/share/mirai/hypr/hyprlock.conf)
source = $MIRAI_HYPR_DIR/hyprlock.conf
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
        mkdir -p "$CONFIG_HOME/zsh"
        cp -rf "$REPO_ROOT/zsh/." "$CONFIG_HOME/zsh/"
        find "$CONFIG_HOME/zsh" -type d -exec chmod 755 {} +
        find "$CONFIG_HOME/zsh" -type f -exec chmod 644 {} +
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
