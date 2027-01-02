cmd_update() {
    local force=0 check=0 reviewed=""
    case "${1:-}" in
        --reviewed)
            reviewed="${2:-}"
            [[ "$reviewed" =~ ^[0-9a-f]{40,64}$ ]] || return 2
            ;;
        --force|-f) force=1 ;;
        --check) check=1 ;;
        "") ;;
        *) echo "Usage: mirai update [--check|--force]" >&2; return 2 ;;
    esac
    echo "==> Updating Mirai Desktop Shell..."

    # 1. Locate repository root
    local repo_dir=""
    local state_repo_file="$STATE_DIR/repo-path"
    if [[ -f "$state_repo_file" ]]; then
        repo_dir="$(cat "$state_repo_file" 2>/dev/null || true)"
    fi
    if [[ -z "$repo_dir" || ! -e "$repo_dir/.git" ]]; then
        repo_dir="$REPO_ROOT"
    fi
    if [[ ! -e "$repo_dir/.git" ]]; then
        echo "Error: Mirai git repository not found at '$repo_dir'." >&2
        return 1
    fi

    echo "==> Repository found: $repo_dir"
    cd "$repo_dir"

    if (( check )); then
        git status -sb
        python3 "$repo_dir/lib/deploy.py" check
        return
    fi

    # 2. Check for uncommitted git changes
    if ! git diff-index --quiet HEAD -- 2>/dev/null; then
        if [[ $force -ne 1 ]]; then
            echo "Error: Working directory has uncommitted changes. Aborting update." >&2
            echo "Pass 'mirai update --force' to bypass or commit your changes first." >&2
            return 1
        fi
        echo "Warning: Uncommitted changes detected, but --force specified. Continuing..."
    fi

    # 3. Pull latest changes if remote tracking branch is configured
    echo "==> Pulling latest changes from git..."
    if [[ -n "$reviewed" ]]; then
        # Install only the fetched revision shown in the confirmation dialog.
        [[ "$(git branch --show-current)" == main && "$(git rev-parse --abbrev-ref '@{u}')" == origin/main &&
           "$(git rev-parse origin/main)" == "$reviewed" ]] || { echo "Checkout changed. Check again."; return 1; }
        git merge-base --is-ancestor HEAD "$reviewed" || return 1
        git merge --ff-only "$reviewed"
    elif git rev-parse --abbrev-ref --symbolic-full-name @{u} >/dev/null 2>&1; then
        if ! git pull --ff-only; then
            echo "Error: Fast-forward git pull failed. Resolve git conflicts manually." >&2
            return 1
        fi
    else
        echo "Note: No upstream tracking branch configured. Skipping git pull."
    fi

    local commit_hash
    commit_hash="$(git rev-parse --short HEAD 2>/dev/null || echo "unknown")"

    switch_release "$repo_dir" all
    echo "Mirai updated to $commit_hash"
}

reload_session() {
    if [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
        hyprctl reload || return 1
    fi
    if (( running )); then
        cmd_restart 9>&- || return 1
    fi
    return 0
}

switch_release() {
    local source="$1" operation="$2" running=0
    if get_mirai_pid >/dev/null 2>&1; then running=1; fi
    echo "Building release"
    python3 "$source/lib/deploy.py" "$operation"
    echo "Reloading session"
    if ! reload_session; then
        echo "Session reload failed. Restoring previous release." >&2
        python3 "$source/lib/deploy.py" rollback
        reload_session || echo "Recovery needs a manual session restart" >&2
        return 1
    fi
}

cmd_doctor() {
    local name failed=0
    for name in "$QS_BIN" hyprctl git make python3 flock mirai-lockstate-monitor mirai-bluetooth-agent; do
        command -v "$name" || { echo "Missing command $name"; failed=1; }
    done
    for name in "$MIRAI_QML_DEPLOY/shell.qml" "$MIRAI_HYPR_DEPLOY/hyprland.lua" "$STATE_DIR/repo-path" "${XDG_CONFIG_HOME:-$HOME/.config}/themes/current"; do
        [[ -r "$name" ]] || { echo "Missing $name"; failed=1; }
    done
    cmd_status
    return "$failed"
}

cmd_logs() {
    local mode=-n100
    if [[ "${1:-}" == --follow ]]; then mode=-f; shift; fi
    case "${1:-update}" in
        update|install|shell) tail "$mode" "$STATE_DIR/logs/${1:-update}.log" ;;
        *) echo "Usage: mirai logs [--follow] [update|install|shell]" >&2; return 2 ;;
    esac
}
