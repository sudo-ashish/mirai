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
