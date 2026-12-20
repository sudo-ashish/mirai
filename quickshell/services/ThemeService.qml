pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root

    readonly property string themesDir: Quickshell.env("HOME") + "/.config/themes"
    readonly property string currentThemeId: ConfigService.appearance.theme || "gruvbox"
    readonly property string currentTheme: currentThemeId
    readonly property string colorsTomlPath: themesDir + "/" + currentThemeId + "/colors.toml"
    readonly property string iconsThemePath: themesDir + "/" + currentThemeId + "/icons.theme"
    property string iconTheme: "Yaru-blue"
    property bool isOpen: false

    function _applyIconThemeText(rawText) {
        const lines = String(rawText || "").split("\n");
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i].trim();
            if (!line || line.charAt(0) === "#") continue;
            if (line.indexOf("=") !== -1) {
                const parts = line.split("=");
                const key = parts[0].trim().toLowerCase();
                const val = parts.slice(1).join("=").trim().replace(/^["']|["']$/g, "");
                if ((key === "icontheme" || key === "icon_theme" || key === "inherits" || key === "name") && val.length > 0) {
                    ThemeService.iconTheme = val;
                    return;
                }
            } else {
                ThemeService.iconTheme = line.replace(/^["']|["']$/g, "");
                return;
            }
        }
        ThemeService.iconTheme = "Yaru-blue";
    }

    onIconsThemePathChanged: {
        _iconThemeFile.reload();
    }

    readonly property FileView _iconThemeFile: FileView {
        path: ThemeService.iconsThemePath
        watchChanges: true
        printErrors: false
        onLoaded: ThemeService._applyIconThemeText(text())
        onFileChanged: reload()
        onLoadFailed: ThemeService.iconTheme = "Yaru-blue"
    }

    // =========================================================================
    // Direct FileView Watcher for Active Theme's colors.toml
    // =========================================================================
    property FileView colorsFile: FileView {
        id: view
        path: root.colorsTomlPath
        watchChanges: true
        atomicWrites: false

        onTextChanged: {
            root._reloadColors(view.text());
        }
        onLoaded: {
            root._reloadColors(view.text());
        }
    }

    // =========================================================================
    // Private Raw Palette Storage (Strictly Hidden)
    // =========================================================================
    property var _raw: ({})

    function _parseToml(text) {
        var raw = {};
        if (!text) return raw;
        var lines = text.split("\n");
        for (var i = 0; i < lines.length; i++) {
            var line = lines[i].trim();
            if (!line || line.startsWith("#")) continue;
            var eq = line.indexOf("=");
            if (eq === -1) continue;
            var k = line.substring(0, eq).trim();
            var v = line.substring(eq + 1).trim();
            if ((v.startsWith('"') && v.endsWith('"')) || (v.startsWith("'") && v.endsWith("'"))) {
                v = v.substring(1, v.length - 1);
            }
            if (v && !v.startsWith("#") && /^[0-9a-fA-F]{3,8}$/.test(v)) {
                v = "#" + v;
            }
            raw[k] = v;
        }
        return raw;
    }

    function _reloadColors(text) {
        root._raw = _parseToml(text);
    }

    // =========================================================================
    // Clean Public Semantic Tokens
    // =========================================================================
    // Surfaces
    readonly property color bg: root._raw["background"] || "#282828"
    readonly property color bgDark: root._raw["dark_background"] || root._raw["color0"] || "#1d2021"
    readonly property color bgDarker: root._raw["darker_background"] || "#141617"
    readonly property color surface: root._raw["lighter_background"] || root._raw["selection"] || "#3c3836"
    readonly property color surfaceHigh: root._raw["selection_background"] || root._raw["selection"] || "#504945"
    readonly property color surfaceHighest: root._raw["color8"] || "#665c54"

    // Text & Foregrounds
    readonly property color fg: root._raw["foreground"] || "#ebdbb2"
    readonly property color fgMuted: root._raw["muted"] || root._raw["dark_foreground"] || root._raw["color8"] || "#928374"
    readonly property color fgBright: root._raw["bright_foreground"] || root._raw["color15"] || "#fbf1c7"

    // Accents & Selection
    readonly property color accent: root._raw["accent"] || root._raw["blue"] || "#7daea3"
    readonly property color accentContainer: withAlpha(accent, 0.20)
    readonly property color onAccent: root._raw["darker_background"] || "#141617"
    readonly property color border: root._raw["selection"] || root._raw["color0"] || "#3c3836"
    readonly property color selection: root._raw["selection"] || "#3c3836"

    // Semantic Status
    readonly property color success: root._raw["green"] || root._raw["bright_green"] || "#a9b665"
    readonly property color warning: root._raw["yellow"] || root._raw["bright_yellow"] || root._raw["orange"] || "#d8a657"
    readonly property color danger: root._raw["red"] || root._raw["bright_red"] || "#ea6962"
    readonly property color info: root._raw["blue"] || root._raw["cyan"] || root.accent

    // Palette & Semantic Compatibility Aliases
    readonly property color background: root.bg
    readonly property color foreground: root.fg
    readonly property color muted: root.fgMuted
    readonly property color bright_foreground: root.fgBright
    readonly property color surfaceBase: root.withAlpha(root.bg, root.baseOpacity)
    readonly property color surfaceContainer: Qt.rgba(
        Math.min(1.0, root.bg.r + (1.0 - root.bg.r) * 0.05),
        Math.min(1.0, root.bg.g + (1.0 - root.bg.g) * 0.05),
        Math.min(1.0, root.bg.b + (1.0 - root.bg.b) * 0.05),
        root.baseOpacity
    )
    readonly property color surfaceContainerHigh: Qt.rgba(
        Math.min(1.0, root.bg.r + (1.0 - root.bg.r) * 0.09),
        Math.min(1.0, root.bg.g + (1.0 - root.bg.g) * 0.09),
        Math.min(1.0, root.bg.b + (1.0 - root.bg.b) * 0.09),
        root.baseOpacity
    )
    readonly property color surfaceContainerHighest: Qt.rgba(
        Math.min(1.0, root.bg.r + (1.0 - root.bg.r) * 0.14),
        Math.min(1.0, root.bg.g + (1.0 - root.bg.g) * 0.14),
        Math.min(1.0, root.bg.b + (1.0 - root.bg.b) * 0.14),
        root.baseOpacity
    )
    readonly property color secondaryContainer: root.accentContainer
    readonly property color onSecondaryContainer: root.fgBright
    readonly property color cardBg: root.surface
    readonly property color cardBgHover: root.surfaceHigh
    readonly property color separator: root.border
    readonly property color outline: root.border
    readonly property color surfaceVariant: root.surfaceHigh
    readonly property color red: root.danger
    readonly property color bright_red: root._raw["bright_red"] || root._raw["color9"] || root.danger
    readonly property color yellow: root.warning
    readonly property color bright_yellow: root._raw["bright_yellow"] || root._raw["color11"] || root.warning
    readonly property color green: root.success
    readonly property color bright_green: root._raw["bright_green"] || root._raw["color10"] || root.success
    readonly property color blue: root.info
    readonly property color bright_blue: root._raw["bright_blue"] || root._raw["color12"] || root.info
    readonly property color cyan: root._raw["cyan"] || root._raw["color6"] || "#449dab"
    readonly property color bright_cyan: root._raw["bright_cyan"] || root._raw["color14"] || root.cyan
    readonly property color orange: root._raw["orange"] || root._raw["color3"] || "#eb927b"
    readonly property color magenta: root._raw["magenta"] || root._raw["color5"] || "#ad8ee6"
    readonly property color purple: root.magenta
    readonly property color mauve: root.magenta

    // Opacity Tokens
    readonly property bool blurEnabled: ConfigService.appearance.blurEnabled
    readonly property real baseOpacity: blurEnabled ? 0.62 : 1.0
    readonly property real elevatedOpacity: blurEnabled ? 0.88 : 1.0
    readonly property real layerOpacity: blurEnabled ? 0.28 : 1.0
    readonly property real scrimOpacity: blurEnabled ? 0.35 : 0.75

    // Helper: returns color with applied alpha
    function withAlpha(col, alpha) {
        if (!col || col === undefined) return Qt.rgba(0, 0, 0, 0);
        var c = Qt.color(col);
        return Qt.rgba(c.r, c.g, c.b, Math.max(0.0, Math.min(1.0, alpha)));
    }

    // =========================================================================
    // Theme Enumeration
    // =========================================================================
    property var themes: []
    readonly property int middleIndex: themes.length > 0 ? Math.floor(themes.length / 2) : 0

    function centerActiveTheme(list) {
        if (!list || list.length <= 1) return list || [];
        var activeIdx = -1;
        for (var i = 0; i < list.length; i++) {
            if (list[i].isCurrent) {
                activeIdx = i;
                break;
            }
        }
        if (activeIdx === -1) return list;

        var n = list.length;
        var targetMid = Math.floor(n / 2);
        var shift = (activeIdx - targetMid + n) % n;
        if (shift === 0) return list;

        var rotated = [];
        for (var j = 0; j < n; j++) {
            rotated.push(list[(j + shift) % n]);
        }
        return rotated;
    }

    function refresh() {
        refreshThemes();
    }

    property Process _themeDiscoveryProc: Process {
        id: discProc
        command: [
            "python3", "-c",
            "import os, tomllib, json, pathlib\n" +
            "themes_dir = pathlib.Path(os.path.expanduser('~/.config/themes'))\n" +
            "res = []\n" +
            "if themes_dir.is_dir():\n" +
            "    for d in sorted(themes_dir.iterdir()):\n" +
            "        if d.is_dir() and not d.is_symlink() and not d.name.startswith('.'):\n" +
            "            tid = d.name\n" +
            "            tname = tid.replace('-', ' ').replace('_', ' ').title()\n" +
            "            cf = d / 'colors.toml'\n" +
            "            bg = '#282828'; fg = '#ebdbb2'; acc = '#7daea3'\n" +
            "            pal = ['#ea6962', '#a9b665', '#d8a657', '#7daea3', '#d3869b', '#89b482']\n" +
            "            if cf.is_file():\n" +
            "                try:\n" +
            "                    with open(cf, 'rb') as f:\n" +
            "                        data = tomllib.load(f)\n" +
            "                    bg = data.get('background', bg)\n" +
            "                    fg = data.get('foreground', fg)\n" +
            "                    acc = data.get('accent', acc)\n" +
            "                    pal = [data.get(k, pal[i]) for i, k in enumerate(['red', 'green', 'yellow', 'blue', 'magenta', 'cyan'])]\n" +
            "                except Exception:\n" +
            "                    pass\n" +
            "            wp = ''\n" +
            "            bg_dir = d / 'backgrounds'\n" +
            "            if bg_dir.is_dir():\n" +
            "                for img in sorted(bg_dir.iterdir()):\n" +
            "                    if img.suffix.lower() in ['.png', '.jpg', '.jpeg', '.webp']:\n" +
            "                        wp = str(img)\n" +
            "                        break\n" +
            "            if not wp and (d / 'default.png').exists():\n" +
            "                wp = str((d / 'default.png').resolve())\n" +
            "            res.append({'id': tid, 'name': tname, 'background': bg, 'foreground': fg, 'accent': acc, 'palette': pal, 'previewWallpaper': wp})\n" +
            "print(json.dumps(res))\n"
        ]
        stdout: SplitParser {
            onRead: line => {
                try {
                    var parsed = JSON.parse(line.trim());
                    if (Array.isArray(parsed)) {
                        for (var i = 0; i < parsed.length; i++) {
                            parsed[i].isCurrent = (parsed[i].id === root.currentThemeId);
                        }
                        root.themes = root.centerActiveTheme(parsed);
                    }
                } catch (e) { }
            }
        }
    }

    function refreshThemes() {
        discProc.running = true;
    }

    // =========================================================================
    // Full-Desktop Theme Switching
    // =========================================================================
    property Process _themeApplyProc: Process {
        id: applyProc
    }

    function switchTheme(themeId) {
        if (!themeId || typeof themeId !== "string") return false;
        var tid = themeId.trim();

        // 1. Immediately update ConfigService to switch QML colors on next frame
        ConfigService.setTheme(tid);

        // Find and apply theme default wallpaper immediately
        var targetWp = "";
        for (var i = 0; i < root.themes.length; i++) {
            if (root.themes[i].id === tid && root.themes[i].previewWallpaper) {
                targetWp = root.themes[i].previewWallpaper;
                break;
            }
        }
        if (targetWp && targetWp.length > 0) {
            WallpaperService.switchWallpaper(targetWp);
        }

        // 2. Run mirai-theme-apply asynchronously via execDetached
        Quickshell.execDetached(["mirai-theme-apply", tid]);

        // 3. Notify WallpaperService
        WallpaperService.onThemeChanged(tid);

        // Update isCurrent flags in themes list and center active theme
        var updated = [];
        for (var i = 0; i < root.themes.length; i++) {
            var item = root.themes[i];
            item.isCurrent = (item.id === tid);
            updated.push(item);
        }
        root.themes = root.centerActiveTheme(updated);

        return true;
    }

    property bool _blurSyncReady: false
    property var _lastAppliedBlur: undefined

    onBlurEnabledChanged: {
        if (root._blurSyncReady) {
            root.applyBlurEffects(root.blurEnabled, false);
        }
    }

    Connections {
        target: ConfigService.configFile
        function onLoaded() {
            root._blurSyncReady = true;
            root.applyBlurEffects(root.blurEnabled, false);
        }
        function onLoadFailed() {
            root._blurSyncReady = true;
            root.applyBlurEffects(root.blurEnabled, false);
        }
    }

    function applyBlurEffects(enabled, force) {
        var next = Boolean(enabled);
        if (!force && root._lastAppliedBlur === next) {
            return;
        }
        root._lastAppliedBlur = next;

        // 1. Hyprland compositor blur and active/inactive opacity
        var hlConfig = next
            ? "hl.config({ decoration = { blur = { enabled = true }, active_opacity = 0.95, inactive_opacity = 0.88 } })"
            : "hl.config({ decoration = { blur = { enabled = false }, active_opacity = 1.0, inactive_opacity = 1.0 } })";
        Quickshell.execDetached(["hyprctl", "eval", hlConfig]);

        // 2. Dual-alpha layer rule
        var hlLayer = next
            ? "hl.layer_rule({ name = 'mirai-blur', match = { namespace = '^mirai-.*' }, blur = true, blur_popups = true, ignore_alpha = 0.57 })"
            : "hl.layer_rule({ name = 'mirai-blur', match = { namespace = '^mirai-.*' }, blur = false, blur_popups = false, ignore_alpha = 0.0 })";
        Quickshell.execDetached(["hyprctl", "eval", hlLayer]);

        // 3. Kitty terminal background opacity & SIGUSR1 reload
        var kittyOpacity = next ? "0.8" : "1.0";
        var kittyScript = "conf=\"$HOME/.config/kitty/kitty.conf\"\n" +
            "if [ -f \"$conf\" ]; then\n" +
            "  if grep -qE '^[[:space:]]*background_opacity[[:space:]]+' \"$conf\" 2>/dev/null; then\n" +
            "    sed -i -E \"s/^[[:space:]]*background_opacity[[:space:]]+.*/background_opacity " + kittyOpacity + "/\" \"$conf\"\n" +
            "  else\n" +
            "    printf '\\nbackground_opacity %s\\n' \"" + kittyOpacity + "\" >> \"$conf\"\n" +
            "  fi\n" +
            "fi\n" +
            "pkill -SIGUSR1 -u \"$(id -u)\" -x kitty 2>/dev/null || true\n";
        Quickshell.execDetached(["bash", "-c", kittyScript]);
    }

    function setBlurEnabled(enabled) {
        var next = Boolean(enabled);
        root._blurSyncReady = true;
        ConfigService.setBlurEnabled(next);
        root.applyBlurEffects(next, true);
    }

    function toggleBlur() {
        setBlurEnabled(!root.blurEnabled);
    }

    // =========================================================================
    // IPC Target
    // =========================================================================
    IpcHandler {
        target: "theme"

        function get(): string {
            return root.currentThemeId;
        }

        function list(): string {
            return JSON.stringify(root.themes);
        }

        function toggleBlur(): string {
            root.toggleBlur();
            return root.blurEnabled ? "enabled" : "disabled";
        }

        function setBlur(val: bool): string {
            root.setBlurEnabled(val);
            return "ok";
        }

        function setBlurEnabled(val: bool): string {
            root.setBlurEnabled(val);
            return "ok";
        }

        function getBlur(): string {
            return JSON.stringify({
                blurEnabled: root.blurEnabled,
                baseOpacity: root.baseOpacity,
                elevatedOpacity: root.elevatedOpacity,
                layerOpacity: root.layerOpacity,
                surfaceBaseAlpha: root.surfaceBase.a
            });
        }

        function switchTheme(id: string): string {
            return root.switchTheme(id) ? "ok" : "error";
        }

        function reload(): string {
            view.reload();
            return "ok";
        }

        function ping(): string {
            return "pong";
        }
    }

    Component.onCompleted: {
        refreshThemes();
        Qt.callLater(function() {
            if (!root._blurSyncReady) {
                root._blurSyncReady = true;
                root.applyBlurEffects(root.blurEnabled, false);
            }
        });
    }
}
