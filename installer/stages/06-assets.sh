# ------------------------------------------------------------------------------
# Stage 06: Themes, Wallpapers, XDG Media Defaults & Mirai .config.json
# ------------------------------------------------------------------------------
configure_nautilus_bookmarks() {
    local dl_dir="$HOME/Downloads"
    local doc_dir="$HOME/Documents"
    local music_dir="$HOME/Music"
    local pic_dir="$HOME/Pictures"

    if [[ -f "$CONFIG_HOME/user-dirs.dirs" ]]; then
        # shellcheck disable=SC1090
        source "$CONFIG_HOME/user-dirs.dirs" 2>/dev/null || true
        dl_dir="${XDG_DOWNLOAD_DIR:-$dl_dir}"
        doc_dir="${XDG_DOCUMENTS_DIR:-$doc_dir}"
        music_dir="${XDG_MUSIC_DIR:-$music_dir}"
        pic_dir="${XDG_PICTURES_DIR:-$pic_dir}"
    fi

    mkdir -p "$dl_dir" "$doc_dir" "$music_dir" "$pic_dir" "$CONFIG_HOME/gtk-3.0"
    local bookmarks_file="$CONFIG_HOME/gtk-3.0/bookmarks"

    python3 - "$bookmarks_file" "$dl_dir" "$doc_dir" "$music_dir" "$pic_dir" <<'PYEOF'
import sys
from pathlib import Path

bookmarks_path = Path(sys.argv[1])
wanted = [
    (Path(sys.argv[2]).as_uri(), "Downloads"),
    (Path(sys.argv[3]).as_uri(), "Documents"),
    (Path(sys.argv[4]).as_uri(), "Music"),
    (Path(sys.argv[5]).as_uri(), "Pictures"),
]

existing_lines = []
if bookmarks_path.is_file():
    existing_lines = bookmarks_path.read_text(encoding="utf-8", errors="replace").splitlines()

wanted_uris = {uri for uri, _ in wanted}
extra = []
for raw in existing_lines:
    line = raw.strip()
    if not line:
        continue
    uri = line.split()[0]
    if uri not in wanted_uris:
        extra.append(line)

merged = [f"{uri} {label}" for uri, label in wanted] + extra
bookmarks_path.write_text("\n".join(merged) + "\n", encoding="utf-8")
PYEOF
    echo "  Configured Nautilus XDG bookmarks in $bookmarks_file"
}

configure_default_mimeapps() {
    local mimeapps_file="$CONFIG_HOME/mimeapps.list"
    mkdir -p "$CONFIG_HOME"

    python3 - "$mimeapps_file" <<'PYEOF'
import configparser
import sys
from pathlib import Path

mimeapps_path = Path(sys.argv[1])

def read_desktop_mimes(desktop_path: Path) -> list[str]:
    if not desktop_path.is_file():
        return []
    for line in desktop_path.read_text(encoding="utf-8", errors="replace").splitlines():
        if line.startswith("MimeType="):
            return [m.strip() for m in line.split("=", 1)[1].split(";") if m.strip()]
    return []

img_mimes = list(dict.fromkeys([
    "image/png", "image/x-png", "image/jpeg", "image/jpg", "image/pjpeg",
    "image/webp", "image/gif", "image/bmp", "image/x-bmp", "image/svg+xml",
    "image/tiff", "image/tiff-fx", "image/avif", "image/heif", "image/jxl",
    "image/qoi", "image/x-farbfeld", "image/x-icon",
    *read_desktop_mimes(Path("/usr/share/applications/imv.desktop")),
]))

media_mimes = list(dict.fromkeys([
    "video/mp4", "application/x-extension-mp4", "video/x-matroska", "video/mkv",
    "video/webm", "video/avi", "video/x-msvideo", "video/vnd.avi", "video/quicktime",
    "video/mpeg", "video/ogg", "video/x-flv", "video/flv", "video/3gpp",
    "video/x-ms-wmv", "video/mp2t", "audio/mpeg", "audio/mp3", "audio/x-mp3",
    "audio/flac", "audio/ogg", "audio/opus", "audio/wav", "audio/x-wav",
    "audio/aac", "audio/x-aac", "audio/m4a", "audio/x-m4a", "audio/mp4",
    "audio/webm", "audio/x-matroska", "application/ogg", "application/x-ogg",
    "application/x-matroska",
    *read_desktop_mimes(Path("/usr/share/applications/mpv.desktop")),
]))

cfg = configparser.RawConfigParser(interpolation=None)
cfg.optionxform = str
if mimeapps_path.is_file():
    cfg.read(mimeapps_path, encoding="utf-8")

for sec in ("Default Applications", "Added Associations"):
    if not cfg.has_section(sec):
        cfg.add_section(sec)

def assign_default(mime_type: str, desktop_id: str):
    cfg.set("Default Applications", mime_type, desktop_id)
    prev = cfg.get("Added Associations", mime_type, fallback="")
    items = [p for p in prev.split(";") if p.strip()]
    ordered = [desktop_id] + [p for p in items if p != desktop_id]
    cfg.set("Added Associations", mime_type, ";".join(ordered) + ";")

for m in img_mimes:
    assign_default(m, "imv.desktop")
for m in media_mimes:
    assign_default(m, "mpv.desktop")

with open(mimeapps_path, "w", encoding="utf-8") as f:
    cfg.write(f, space_around_delimiters=False)
PYEOF
    echo "  Set default image viewer (imv) and video/media player (mpv) in $mimeapps_file"
}

step_assets() {
    echo "==> [06-assets] Deploying themes, wallpapers, XDG bookmarks, media defaults & configs..."
    local themes_dest="$CONFIG_HOME/themes"
    local bg_dest="$HOME/Pictures/Background"
    local wallpaper_share="$DATA_HOME/wallpapers"
    local config_file="$MIRAI_DATA_DIR/.config.json"

    if [[ $DRY_RUN -eq 1 ]]; then
        echo "[DRY-RUN] Would deploy themes/ to $themes_dest, wallpapers to $bg_dest, compile themes via mirai-theme-apply --all --setup, set Nautilus bookmarks & imv/mpv defaults, and initialize $config_file"
        return 0
    fi

    if command -v xdg-user-dirs-update >/dev/null 2>&1; then
        xdg-user-dirs-update 2>/dev/null || true
    fi
    mkdir -p "$HOME/Pictures" "$DATA_HOME" "$CONFIG_HOME" "$themes_dest"
    configure_nautilus_bookmarks
    configure_default_mimeapps

    # Existing galleries may contain personal changes and generated theme files.
    if [[ -z "$(ls -A "$themes_dest")" ]]; then
        if [[ -d "$REPO_ROOT/themes" ]]; then
            cp -rf "$REPO_ROOT/themes/." "$themes_dest/"
            echo "  Deployed themes to $themes_dest"

            mkdir -p "$bg_dest" "$wallpaper_share"
            shopt -s nullglob
            local t_dir img img_base
            for t_dir in "$themes_dest/"*/backgrounds; do
                [[ -d "$t_dir" && "$(basename "$(dirname "$t_dir")")" != "current" ]] || continue
                for img in "$t_dir/"*; do
                    [[ -f "$img" ]] || continue
                    img_base="$(basename "$img")"
                    if [[ ! -e "$bg_dest/$img_base" && ! -L "$bg_dest/$img_base" ]]; then
                        ln -sfn "$img" "$bg_dest/$img_base" 2>/dev/null || true
                    fi
                    if [[ ! -e "$wallpaper_share/$img_base" && ! -L "$wallpaper_share/$img_base" ]]; then
                        ln -sfn "$img" "$wallpaper_share/$img_base" 2>/dev/null || true
                    fi
                done
            done
            shopt -u nullglob
        fi

        if [[ ! -L "$themes_dest/current" && ! -e "$themes_dest/current" ]]; then
            local t
            for t in gruvbox kanagawa tokyo-night catppuccin everforest nord; do
                if [[ -d "$themes_dest/$t" ]]; then
                    ln -sfn "$themes_dest/$t" "$themes_dest/current"
                    echo "  Initialized ~/.config/themes/current -> $t"
                    break
                fi
            done
        fi

        local apply_bin=""
        if [[ -x "$BIN_DIR/mirai-theme-apply" ]]; then
            apply_bin="$BIN_DIR/mirai-theme-apply"
        elif [[ -x "$REPO_ROOT/bin/mirai-theme-apply" ]]; then
            apply_bin="$REPO_ROOT/bin/mirai-theme-apply"
        fi

        if [[ -n "$apply_bin" ]]; then
            "$apply_bin" --all 2>/dev/null || true
            "$apply_bin" --setup 2>/dev/null || true
            echo "  Compiled theme configs and linked Kitty & btop themes."
        fi

    else
        echo "  Existing themes and wallpapers preserved."
    fi

    if [[ ! -f "$config_file" ]]; then
        mkdir -p "$MIRAI_DATA_DIR"
        cat <<'EOF' > "$config_file"
{
  "schemaVersion": 1,
  "bar": {
    "visible": true,
    "pillStyle": "compact",
    "showBorder": false,
    "batteryStyle": "icon"
  },
  "appearance": {
    "theme": "gruvbox",
    "wallpaper": "",
    "blurEnabled": true,
    "iconPack": "material",
    "textFont": "JetBrainsMono Nerd Font",
    "monoFont": "JetBrainsMono Nerd Font",
    "textSize": 12
  },
  "notifications": {
    "dnd": false
  },
  "network": {
    "dnsProvider": "DHCP"
  },
  "bluetooth": {
    "autoConnect": true,
    "lastDeviceAddress": "",
    "lastDeviceName": ""
  },
  "audio": {
    "maxVolume": 100
  },
  "borders": {
    "polkitInput": false
  }
}
EOF
        local default_wp=""
        if [[ -L "$themes_dest/current/default.png" || -f "$themes_dest/current/default.png" ]]; then
            default_wp="$(readlink -f "$themes_dest/current/default.png" 2>/dev/null || echo "$themes_dest/current/default.png")"
        fi
        if [[ -n "$default_wp" && -f "$default_wp" ]] && command -v jq >/dev/null 2>&1; then
            local tmp_cfg="${config_file}.tmp.$$"
            jq --arg wp "$default_wp" '.appearance.wallpaper = $wp' "$config_file" > "$tmp_cfg" && mv -f "$tmp_cfg" "$config_file"
        fi
        echo "  Created default user configuration at $config_file"
    else
        echo "  Existing user configuration preserved at $config_file"
    fi
}
