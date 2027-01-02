_find_quickshell_pid() {
    local hint="${1:-}"
    local p cmdline
    for p in $(pgrep -u "$UID" -x 'quickshell|qs' 2>/dev/null || true); do
        cmdline="$(tr '\0' ' ' < "/proc/$p/cmdline" 2>/dev/null || true)"
        if [[ -n "$hint" ]]; then
            if [[ "$cmdline" == *"$hint"* || "$cmdline" == *"mirai"* ]]; then
                echo "$p"
            fi
        elif [[ "$cmdline" == *"$MIRAI_QML_DEPLOY"* || "$cmdline" == *"mirai/quickshell"* || "$cmdline" == *"quickshell/mirai"* ]]; then
            echo "$p"
            return 0
        fi
    done
}

get_mirai_pid() {
    # Check PID file first
    if [[ -f "$PID_FILE" ]]; then
        local p comm=""
        p="$(cat "$PID_FILE" 2>/dev/null | tr -d '[:space:]' || true)"
        if [[ -n "$p" && "$p" =~ ^[0-9]+$ ]] && kill -0 "$p" 2>/dev/null; then
            comm="$(ps -p "$p" -o comm= 2>/dev/null || true)"
            if [[ "$comm" == "quickshell" || "$comm" == "qs" ]]; then
                echo "$p"
                return 0
            fi
        fi
        rm -f "$PID_FILE" 2>/dev/null || true
    fi

    local found
    found="$(_find_quickshell_pid | head -n1 || true)"
    if [[ -n "$found" ]]; then
        echo "$found"
        return 0
    fi
    return 1
}

cmd_start() {
    if get_mirai_pid >/dev/null 2>&1; then
        echo "Mirai is already running (PID: $(get_mirai_pid))."
        return 0
    fi

    echo "==> Starting Mirai..."

    # Terminate legacy desktop shell daemons
    killall -q waybar swaync swayosd-server hyprpolkitagent 2>/dev/null || true

    mkdir -p "$MIRAI_DATA_DIR"

    # Choose QML source: deployed ~/.local/share/mirai/quickshell or local repo
    local target_path="$MIRAI_QML_DEPLOY"
    if [[ ! -d "$target_path" && -d "$REPO_ROOT/quickshell" ]]; then
        target_path="$REPO_ROOT/quickshell"
    fi

    # Ensure system icon theme and data directories are exported for Quickshell image://icon/
    local current_icon_theme=""
    if [[ -f "${XDG_CONFIG_HOME:-$HOME/.config}/themes/current/icons.theme" ]]; then
        current_icon_theme="$(head -n 1 "${XDG_CONFIG_HOME:-$HOME/.config}/themes/current/icons.theme" 2>/dev/null | tr -d '\r\n' | xargs)"
    elif [[ -f "$HOME/themes/current/icons.theme" ]]; then
        current_icon_theme="$(head -n 1 "$HOME/themes/current/icons.theme" 2>/dev/null | tr -d '\r\n' | xargs)"
    fi
    export QS_ICON_THEME="${QS_ICON_THEME:-${current_icon_theme:-$(gsettings get org.gnome.desktop.interface icon-theme 2>/dev/null | tr -d "'" || echo Adwaita)}}"
    export XDG_DATA_DIRS="${XDG_DATA_DIRS:-$HOME/.local/share:/usr/local/share:/usr/share}"

    export QS_NO_RELOAD_POPUP=1
    mkdir -p "$STATE_DIR/logs"
    local daemon=quickshell
    command -v "$daemon" >/dev/null || daemon="$QS_BIN"
    "$daemon" -d -p "$target_path" >>"$STATE_DIR/logs/shell.log" 2>&1 || return 1
    sleep 0.5
    local new_pid=""
    new_pid="$(_find_quickshell_pid "$target_path" | tail -n1 || true)"
    if [[ -n "$new_pid" ]]; then
        echo "$new_pid" > "$PID_FILE"
        echo "Mirai started successfully (PID: $new_pid)."
    else
        echo "Error: Failed to start Mirai." >&2
        return 1
    fi
}

_wallpaper_apply_and_sync() {
    local action="$1"
    shift || true
    if command -v mirai-wallpaper >/dev/null 2>&1; then
        mirai-wallpaper "$action" "$@"
        local cur_wp
        cur_wp="$(mirai-wallpaper current 2>/dev/null || true)"
        if [[ -n "$cur_wp" ]]; then
            call_ipc wallpaper sync "$cur_wp" 2>/dev/null || true
        fi
    else
        local ipc_cmd="$action"
        [[ "$ipc_cmd" == "switch" ]] && ipc_cmd="set"
        call_ipc wallpaper "$ipc_cmd" "$@" 2>/dev/null || true
    fi
}

cmd_stop() {
    local pid
    if pid="$(get_mirai_pid 2>/dev/null)"; then
        echo "==> Stopping Mirai (PID: $pid)..."
        kill -TERM "$pid" 2>/dev/null || true
        rm -f "$PID_FILE" 2>/dev/null || true
        sleep 0.2
        if kill -0 "$pid" 2>/dev/null; then
            kill -KILL "$pid" 2>/dev/null || true
        fi
        echo "Mirai stopped."
    else
        echo "Mirai is not running."
    fi
}

cmd_restart() {
    cmd_stop
    sleep 0.3
    cmd_start
}

cmd_status() {
    local pid
    if pid="$(get_mirai_pid 2>/dev/null)"; then
        local pill_style=""
        local theme=""
        local ipc_status="CONNECTED"
        if command -v "$QS_BIN" >/dev/null 2>&1; then
            pill_style="$(call_ipc config get 2>/dev/null | jq -r '.bar.pillStyle // empty' 2>/dev/null || true)"
            theme="$(call_ipc theme get 2>/dev/null || true)"
            if [[ -z "$pill_style" ]]; then
                ipc_status="UNRESPONSIVE"
            fi
        fi
        echo "Mirai status: RUNNING"
        echo "  PID:        $pid"
        echo "  IPC:        $ipc_status"
        if [[ -n "$pill_style" ]]; then
            echo "  Pill Style: $pill_style"
        fi
        if [[ -n "$theme" ]]; then
            echo "  Theme:      $theme"
        fi
    else
        echo "Mirai status: STOPPED"
    fi
}
