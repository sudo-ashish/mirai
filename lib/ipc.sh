cmd_paths() {
    local active_qml="$MIRAI_QML_DEPLOY"
    if [[ ! -d "$active_qml" && -d "$REPO_ROOT/quickshell" ]]; then
        active_qml="$REPO_ROOT/quickshell"
    fi
    local themes_dir="${XDG_CONFIG_HOME:-$HOME/.config}/themes"
    echo "Mirai Runtime Paths:"
    echo "  Data Dir:     $MIRAI_DATA_DIR"
    echo "  QML Dir:      $active_qml"
    echo "  Hypr Dir:     $MIRAI_HYPR_DEPLOY"
    echo "  Zsh Dir:      $MIRAI_ZSH_DEPLOY"
    echo "  Config JSON:  $MIRAI_DATA_DIR/.config.json"
    echo "  Themes Dir:   $themes_dir"
    echo "  State Dir:    $STATE_DIR"
    echo "  Hypr Stub:    ${XDG_CONFIG_HOME:-$HOME/.config}/hypr/hyprland.lua"
}

call_ipc() {
    local target="$1"
    local method="$2"
    shift 2 || true
    local out=""

    if ! command -v "$QS_BIN" >/dev/null 2>&1; then
        echo "Error: 'qs' or 'quickshell' not found in PATH." >&2
        return 1
    fi

    # 1. Deployed QML directory (-p ~/.local/share/mirai/quickshell)
    if [[ -d "$MIRAI_QML_DEPLOY" ]]; then
        if out=$("$QS_BIN" ipc -p "$MIRAI_QML_DEPLOY" call "$target" "$method" "$@" 2>&1) && [[ ! "$out" =~ "not found" && ! "$out" =~ "No running instances" ]]; then
            printf '%s\n' "$out"
            return 0
        fi
        if [[ -f "$MIRAI_QML_DEPLOY/shell.qml" ]]; then
            if out=$("$QS_BIN" ipc -p "$MIRAI_QML_DEPLOY/shell.qml" call "$target" "$method" "$@" 2>&1) && [[ ! "$out" =~ "not found" && ! "$out" =~ "No running instances" ]]; then
                printf '%s\n' "$out"
                return 0
            fi
        fi
    fi

    # 2. Repo fallback when running uninstalled
    local repo_qml="$REPO_ROOT/quickshell"
    if [[ -d "$repo_qml" ]]; then
        if out=$("$QS_BIN" ipc -p "$repo_qml" call "$target" "$method" "$@" 2>&1) && [[ ! "$out" =~ "not found" && ! "$out" =~ "No running instances" ]]; then
            printf '%s\n' "$out"
            return 0
        fi
    fi

    # 3. Direct / named config fallbacks
    if out=$("$QS_BIN" ipc call "$target" "$method" "$@" 2>&1) && [[ ! "$out" =~ "not found" && ! "$out" =~ "No running instances" ]]; then
        printf '%s\n' "$out"
        return 0
    fi
    if out=$("$QS_BIN" ipc -c mirai call "$target" "$method" "$@" 2>&1); then
        printf '%s\n' "$out"
        return 0
    fi

    return 1
}
