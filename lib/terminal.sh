get_terminal_emulator() {
    for t in kitty foot "${TERMINAL:-}" alacritty ghostty wezterm gnome-terminal xfce4-terminal xterm; do
        if [[ -n "$t" ]] && command -v "$t" >/dev/null 2>&1; then
            echo "$t"
            return 0
        fi
    done
    echo "kitty"
}

cmd_terminal() {
    local mode="normal"
    if [[ $# -gt 0 ]]; then
        case "$1" in
            float|--float)
                mode="float"
                shift
                ;;
            pin|--pin)
                mode="pin"
                shift
                ;;
            normal|--normal)
                mode="normal"
                shift
                ;;
        esac
    fi

    local term
    term="$(get_terminal_emulator)"

    local term_args=()
    if [[ "$mode" == "float" || "$mode" == "pin" ]]; then
        local tui="${1:-}"
        local class="tui-$tui"
        local title="$tui"

        if [[ -z "$tui" ]]; then
            tui="terminal"
            class="tui-terminal"
            title="terminal"
        fi

        if [[ "$mode" == "pin" ]]; then
            class="tui-pin-$tui"
            title="pin-$tui"
        fi

        local address=""
        if command -v hyprctl >/dev/null 2>&1 && command -v jq >/dev/null 2>&1; then
            address=$(
                hyprctl clients -j 2>/dev/null |
                    jq -r --arg class "$class" \
                        '.[] | select(.class == $class) | .address' 2>/dev/null |
                    head -n1
            )
        fi

        if [[ -n "$address" && "$address" != "null" ]]; then
            hyprctl dispatch "hl.dsp.focus({ window = \"address:$address\" })" 2>/dev/null || \
            hyprctl dispatch focuswindow "address:$address" 2>/dev/null || true
            return 0
        fi

        case "$term" in
            kitty)     term_args+=(--class "$class" --title "$title") ;;
            foot)      term_args+=(--app-id "$class" --title "$title") ;;
            alacritty) term_args+=(--class "$class","$class" --title "$title") ;;
            ghostty)   term_args+=(--class="$class" --title="$title") ;;
            *)         term_args+=(--class "$class") ;;
        esac
    fi

    case "$term" in
        foot)
            exec foot "${term_args[@]}" "$@"
            ;;
        wezterm)
            if [[ "$mode" == "normal" ]]; then
                if [[ $# -gt 0 ]]; then
                    exec wezterm start -- "$@"
                else
                    exec wezterm start
                fi
            elif [[ $# -gt 0 ]]; then
                exec wezterm "${term_args[@]}" -e "$@"
            else
                exec wezterm "${term_args[@]}"
            fi
            ;;
        *)
            if [[ $# -gt 0 ]]; then
                exec "$term" "${term_args[@]}" -e "$@"
            else
                exec "$term" "${term_args[@]}"
            fi
            ;;
    esac
}
