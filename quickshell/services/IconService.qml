pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

/**
 * IconService resolves XDG icon names, Flatpak/AUR exports, desktop IDs,
 * and symbolic icon fallbacks across the active icon theme hierarchy.
 */
QtObject {
    id: root

    readonly property string activeIconTheme: ThemeService.iconTheme || "Yaru-blue"

    property var iconMap: ({})
    property int revision: 0
    property bool ready: false

    readonly property string _scannerScript: [
        "import json, os, re, sys",
        "from collections import deque",
        "",
        "active_theme = (sys.argv[1] if len(sys.argv) > 1 and sys.argv[1].strip() else 'Yaru-blue').strip()",
        "home = os.path.expanduser('~')",
        "xdg_data_home = os.environ.get('XDG_DATA_HOME', os.path.join(home, '.local', 'share'))",
        "xdg_data_dirs = [p for p in os.environ.get('XDG_DATA_DIRS', '/usr/local/share:/usr/share').split(':') if p]",
        "",
        "icon_bases = []",
        "for candidate in [",
        "    os.path.join(xdg_data_home, 'icons'),",
        "    os.path.join(home, '.icons'),",
        "    os.path.join(xdg_data_home, 'flatpak', 'exports', 'share', 'icons'),",
        "    '/var/lib/flatpak/exports/share/icons',",
        "    *[os.path.join(d, 'icons') for d in xdg_data_dirs],",
        "]:",
        "    if candidate and candidate not in icon_bases and os.path.isdir(candidate):",
        "        icon_bases.append(candidate)",
        "",
        "def find_theme_dirs(theme_name):",
        "    found = []",
        "    target_lower = theme_name.lower()",
        "    for base in icon_bases:",
        "        direct = os.path.join(base, theme_name)",
        "        if os.path.isdir(direct):",
        "            found.append(direct)",
        "            continue",
        "        try:",
        "            for entry in os.listdir(base):",
        "                if entry.lower() == target_lower:",
        "                    p = os.path.join(base, entry)",
        "                    if os.path.isdir(p):",
        "                        found.append(p)",
        "                        break",
        "        except OSError:",
        "            pass",
        "    return found",
        "",
        "def read_inherits(theme_dir):",
        "    idx = os.path.join(theme_dir, 'index.theme')",
        "    if not os.path.isfile(idx):",
        "        return []",
        "    inherits = []",
        "    in_section = False",
        "    try:",
        "        with open(idx, 'r', encoding='utf-8', errors='replace') as f:",
        "            for raw in f:",
        "                line = raw.strip()",
        "                if not line or line.startswith('#'):",
        "                    continue",
        "                if line.startswith('['):",
        "                    in_section = (line == '[Icon Theme]')",
        "                    continue",
        "                if in_section and line.startswith('Inherits='):",
        "                    for item in line.split('=', 1)[1].split(','):",
        "                        t = item.strip()",
        "                        if t:",
        "                            inherits.append(t)",
        "    except OSError:",
        "        pass",
        "    return inherits",
        "",
        "seeds = [active_theme, 'Yaru-blue', 'Yaru', 'Adwaita', 'Papirus', 'breeze', 'hicolor']",
        "theme_chain = []",
        "seen_themes = set()",
        "queue = deque(s for s in seeds if s)",
        "while queue:",
        "    t = queue.popleft()",
        "    tl = t.lower()",
        "    if tl in seen_themes:",
        "        continue",
        "    tdirs = find_theme_dirs(t)",
        "    if not tdirs:",
        "        continue",
        "    seen_themes.add(tl)",
        "    theme_chain.append((t, tdirs))",
        "    for td in tdirs:",
        "        for inh in read_inherits(td):",
        "            if inh.lower() not in seen_themes:",
        "                queue.append(inh)",
        "",
        "EXT_RANK = {'.svg': 0, '.svgz': 1, '.png': 2, '.xpm': 3}",
        "SIZE_RE = re.compile(r'(?:^|/)(?:(\\d+)x\\1(?:@\\d+)?|scalable)(?:/|$)')",
        "best = {}  # key -> (score_tuple, url)",
        "",
        "def path_size_rank(rel_dir):",
        "    m = SIZE_RE.search(rel_dir.replace('\\\\', '/'))",
        "    if not m:",
        "        return 0",
        "    if m.group(1):",
        "        return -int(m.group(1))",
        "    return -96",
        "",
        "def consider(key, score, fpath):",
        "    if not key:",
        "        return",
        "    prev = best.get(key)",
        "    if prev is None or score < prev[0]:",
        "        best[key] = (score, fpath)",
        "",
        "def index_file(fname, full_path, theme_rank, size_rank):",
        "    stem, ext = os.path.splitext(fname)",
        "    ext = ext.lower()",
        "    if ext not in EXT_RANK:",
        "        return",
        "    if not os.path.isfile(full_path):",
        "        return",
        "    key = stem.lower()",
        "    is_sym = 1 if (key.endswith('-symbolic') or key.endswith('.symbolic')) else 0",
        "    score = (is_sym, theme_rank, EXT_RANK[ext], size_rank)",
        "    consider(key, score, os.path.realpath(full_path))",
        "    if is_sym:",
        "        base_key = key[:-9]",
        "        if base_key:",
        "            consider(base_key, (1, theme_rank, EXT_RANK[ext], size_rank), os.path.realpath(full_path))",
        "",
        "for t_rank, (_tname, tdirs) in enumerate(theme_chain):",
        "    for tdir in tdirs:",
        "        for cur, dirs, files in os.walk(tdir):",
        "            dirs[:] = [d for d in dirs if not d.startswith('cursors')]",
        "            rel = os.path.relpath(cur, tdir)",
        "            srank = path_size_rank(rel)",
        "            for fn in files:",
        "                index_file(fn, os.path.join(cur, fn), t_rank, srank)",
        "",
        "pixmap_rank = len(theme_chain)",
        "pixmap_dirs = [",
        "    os.path.join(xdg_data_home, 'pixmaps'),",
        "    os.path.join(xdg_data_home, 'flatpak', 'exports', 'share', 'pixmaps'),",
        "    '/var/lib/flatpak/exports/share/pixmaps',",
        "    '/usr/share/pixmaps',",
        "    *[os.path.join(d, 'pixmaps') for d in xdg_data_dirs],",
        "]",
        "seen_pdirs = set()",
        "for pdir in pixmap_dirs:",
        "    rp = os.path.realpath(pdir)",
        "    if not os.path.isdir(rp) or rp in seen_pdirs:",
        "        continue",
        "    seen_pdirs.add(rp)",
        "    try:",
        "        for fn in os.listdir(rp):",
        "            index_file(fn, os.path.join(rp, fn), pixmap_rank, -48)",
        "    except OSError:",
        "        pass",
        "",
        "for b in icon_bases:",
        "    try:",
        "        for fn in os.listdir(b):",
        "            index_file(fn, os.path.join(b, fn), pixmap_rank + 1, -48)",
        "    except OSError:",
        "        pass",
        "",
        "app_dirs = [",
        "    os.path.join(xdg_data_home, 'applications'),",
        "    os.path.join(xdg_data_home, 'flatpak', 'exports', 'share', 'applications'),",
        "    '/var/lib/flatpak/exports/share/applications',",
        "    *[os.path.join(d, 'applications') for d in xdg_data_dirs],",
        "]",
        "desktop_rank = pixmap_rank + 2",
        "for adir in app_dirs:",
        "    if not os.path.isdir(adir):",
        "        continue",
        "    for cur, _dirs, files in os.walk(adir):",
        "        for fn in files:",
        "            if not fn.endswith('.desktop'):",
        "                continue",
        "            desk_id = fn[:-8].lower()",
        "            full = os.path.join(cur, fn)",
        "            icon_val = ''",
        "            in_entry = False",
        "            try:",
        "                with open(full, 'r', encoding='utf-8', errors='replace') as df:",
        "                    for raw in df:",
        "                        line = raw.strip()",
        "                        if not line or line.startswith('#'):",
        "                            continue",
        "                        if line.startswith('['):",
        "                            in_entry = (line == '[Desktop Entry]')",
        "                            continue",
        "                        if in_entry and line.startswith('Icon='):",
        "                            icon_val = line.split('=', 1)[1].strip()",
        "                            break",
        "            except OSError:",
        "                continue",
        "            if not icon_val:",
        "                continue",
        "            if os.path.isabs(icon_val):",
        "                if os.path.isfile(icon_val):",
        "                    consider(desk_id, (0, desktop_rank, 0, -64), os.path.realpath(icon_val))",
        "            else:",
        "                ik = os.path.splitext(icon_val.lower())[0]",
        "                resolved = best.get(ik) or best.get(icon_val.lower())",
        "                if resolved:",
        "                    consider(desk_id, (0, desktop_rank, 0, -64), resolved[1])",
        "                    short_id = desk_id.split('.')[-1]",
        "                    if short_id:",
        "                        consider(short_id, (0, desktop_rank + 1, 0, -32), resolved[1])",
        "",
        "out = {k: 'file://' + v[1] for k, v in best.items()}",
        "print(json.dumps({'theme': active_theme, 'count': len(out), 'map': out}, separators=(',', ':')))"
    ].join("\n")

    readonly property Timer _scanDebounce: Timer {
        interval: 250
        repeat: false
        onTriggered: root._startScan()
    }

    readonly property Connections _pkgStampConn: Connections {
        target: PackageService
        function onPkgStampUpdated() { root.refresh(); }
    }

    readonly property Process _scanProc: Process {
        running: false
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                try {
                    const payload = JSON.parse(text || "{}");
                    if (payload && payload.map) {
                        root.iconMap = payload.map;
                        root.ready = true;
                        root.revision += 1;
                    }
                } catch (e) {
                    console.warn("IconService: Failed to parse icon scan JSON:", e);
                }
            }
        }
    }

    onActiveIconThemeChanged: refresh()

    Component.onCompleted: _startScan()

    function refresh() {
        _scanDebounce.restart();
    }

    function _startScan() {
        if (_scanProc.running) {
            _scanDebounce.restart();
            return;
        }
        _scanProc.command = ["python3", "-c", root._scannerScript, root.activeIconTheme];
        _scanProc.running = true;
    }

    function _lookupKey(key) {
        if (!key || !root.iconMap) return "";
        if (root.iconMap[key]) return root.iconMap[key];
        var stripped = key.replace(/\.(png|svgz?|xpm|ico)$/i, "");
        if (stripped !== key && root.iconMap[stripped]) return root.iconMap[stripped];
        if (stripped.endsWith("-symbolic")) {
            const base = stripped.slice(0, -9);
            if (root.iconMap[base]) return root.iconMap[base];
        }
        return "";
    }

    readonly property var _knownIconOverrides: ({
        "antigravity": "file:///usr/share/pixmaps/antigravity.png",
        "antigravity-ide": "file:///usr/share/pixmaps/antigravity-ide.png",
        "antigravity-ide-url-handler": "file:///usr/share/pixmaps/antigravity-ide.png",
        "pinentry": "file:///usr/share/pixmaps/pinentry.png",
        "spotify-launcher": "file:///usr/share/pixmaps/spotify-launcher.png",
        "network-wired": "file:///usr/share/icons/Adwaita/symbolic/devices/network-wired-symbolic.svg",
        "multimedia-photo-viewer": "file:///usr/share/icons/Adwaita/symbolic/categories/applications-multimedia-symbolic.svg"
    })

    /**
     * Resolve an icon path or XDG icon name via overrides and scanned icon theme table,
     * falling back to Quickshell.iconPath(..., true) when absent.
     */
    function resolve(iconNameOrPath) {
        var _rev = root.revision; // Establish reactive binding on icon index updates.
        var raw = String(iconNameOrPath || "").trim();
        if (raw.length === 0) return "";
        if (raw.indexOf("file://") === 0 || raw.indexOf("image://") === 0 ||
            raw.indexOf("qrc:/") === 0 || raw.indexOf("http://") === 0 || raw.indexOf("https://") === 0) {
            return raw;
        }
        if (raw.charAt(0) === "/") {
            return "file://" + raw;
        }

        var lower = raw.toLowerCase();
        var cleanedLower = lower.replace(/\.(png|svgz?|xpm|ico)$/i, "");
        if (root._knownIconOverrides[lower]) return root._knownIconOverrides[lower];
        if (root._knownIconOverrides[cleanedLower]) return root._knownIconOverrides[cleanedLower];

        var hit = _lookupKey(lower);
        if (hit.length > 0) return hit;

        if (lower.indexOf(".") !== -1) {
            const clean = lower.replace(/\.desktop$/i, "");
            hit = _lookupKey(clean);
            if (hit.length > 0) return hit;
            const dotIdx = clean.lastIndexOf(".");
            if (dotIdx >= 0 && dotIdx + 1 < clean.length) {
                hit = _lookupKey(clean.slice(dotIdx + 1));
                if (hit.length > 0) return hit;
            }
        }

        return Quickshell.iconPath(raw, true) || "";
    }

    /**
     * Resolve an application's icon using its icon name and optional desktop/app ID.
     */
    function resolveApp(iconName, appId) {
        var fromIcon = resolve(iconName);
        if (fromIcon.length > 0) return fromIcon;
        if (appId) {
            const cleanId = String(appId).trim().replace(/\.desktop$/i, "");
            const fromId = resolve(cleanId);
            if (fromId.length > 0) return fromId;
        }
        return "";
    }
}
