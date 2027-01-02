# ------------------------------------------------------------------------------
# Stage 02: Fonts & Local Icon Theme Indexes
# ------------------------------------------------------------------------------
step_fonts() {
    echo "==> [02-fonts] Setting up fonts and icon indexes..."
    local user_font_dir="$DATA_HOME/fonts"

    if [[ $DRY_RUN -eq 1 ]]; then
        echo "[DRY-RUN] Would verify font packages (${FONT_PACMAN_PKGS[*]} ttf-rubik-vf), ensure MaterialSymbolsRounded.ttf & Deutschlander in $user_font_dir, and rebuild font cache"
        return 0
    fi

    mkdir -p "$user_font_dir"

    if [[ $SKIP_DEPS -eq 0 ]]; then
        install_pacman_list "${FONT_PACMAN_PKGS[@]}"
        local aur_helper
        aur_helper="$(detect_aur_helper)"
        if [[ -n "$aur_helper" ]] && ! pacman -Qi ttf-rubik-vf >/dev/null 2>&1; then
            "$aur_helper" -S --needed --noconfirm ttf-rubik-vf 2>/dev/null || echo "  (Skipping AUR font ttf-rubik-vf)"
        fi
    fi

    if [[ ! -f "$user_font_dir/MaterialSymbolsRounded.ttf" ]]; then
        echo "  Setting up MaterialSymbolsRounded.ttf..."
        local sys_sym_font
        sys_sym_font="$(find /usr/share/fonts -iname '*material*symbols*rounded*.ttf' 2>/dev/null | head -n1 || true)"
        if [[ -n "$sys_sym_font" && -f "$sys_sym_font" ]]; then
            cp -f "$sys_sym_font" "$user_font_dir/MaterialSymbolsRounded.ttf"
            echo "  Copied Material Symbols from $sys_sym_font"
        else
            local tmp_sym_dir
            tmp_sym_dir="$(mktemp -d /tmp/font-sym.XXXXXX)"
            if curl -fsSL -o "$tmp_sym_dir/MaterialSymbolsRounded.ttf" \
                "https://github.com/google/material-design-icons/raw/master/variablefont/MaterialSymbolsRounded%5BFILL%2CGRAD%2Copsz%2Cwght%5D.ttf" 2>/dev/null; then
                cp -f "$tmp_sym_dir/MaterialSymbolsRounded.ttf" "$user_font_dir/MaterialSymbolsRounded.ttf"
                echo "  Downloaded MaterialSymbolsRounded.ttf to $user_font_dir"
            fi
            rm -rf "$tmp_sym_dir"
        fi
    else
        echo "  MaterialSymbolsRounded.ttf already present in $user_font_dir"
    fi

    # Hyprlock display font: Deutschlander
    local has_deutsch=0
    if command -v fc-list >/dev/null 2>&1 && fc-list : family 2>/dev/null | tr ',' '\n' | grep -Fxi -- "Deutschlander" >/dev/null 2>&1; then
        has_deutsch=1
    fi
    if [[ $has_deutsch -eq 0 ]]; then
        echo "  Fetching Deutschlander font for hyprlock..."
        local tmp_dl_dir
        tmp_dl_dir="$(mktemp -d /tmp/font-dl.XXXXXX)"
        if curl -fsSL -o "$tmp_dl_dir/deutschlander.zip" "https://dl.dafont.com/dl/?f=deutschlander" 2>/dev/null; then
            if unzip -q "$tmp_dl_dir/deutschlander.zip" -d "$tmp_dl_dir/out" 2>/dev/null; then
                find "$tmp_dl_dir/out" -type f \( -iname '*.ttf' -o -iname '*.otf' \) -exec cp -f {} "$user_font_dir/" \;
                echo "  Installed Deutschlander to $user_font_dir"
            fi
        fi
        rm -rf "$tmp_dl_dir"
    else
        echo "  Deutschlander font is already present."
    fi

    mkdir -p "$DATA_HOME/icons/hicolor"
    if [[ ! -f "$DATA_HOME/icons/hicolor/index.theme" && -f "/usr/share/icons/hicolor/index.theme" ]]; then
        cp -f "/usr/share/icons/hicolor/index.theme" "$DATA_HOME/icons/hicolor/index.theme" 2>/dev/null || true
    fi
    if command -v gtk-update-icon-cache >/dev/null 2>&1; then
        gtk-update-icon-cache -f "$DATA_HOME/icons/hicolor" >/dev/null 2>&1 || true
    fi

    fc-cache -f "$user_font_dir" 2>/dev/null || true
    fc-cache -f 2>/dev/null || true
}
