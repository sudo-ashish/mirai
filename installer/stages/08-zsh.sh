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
