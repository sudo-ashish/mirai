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
        git clone --depth=1 https://github.com/LazyVim/starter "$nvim_dir" || return 1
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
