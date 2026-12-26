pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root

    property var categories: []
    property var shortcuts: []
    property string keybindsDir: ""
    property bool loading: false
    property string errorMessage: ""

    readonly property int totalCount: shortcuts ? shortcuts.length : 0

    readonly property string _dumpScriptPath: decodeURIComponent(Qt.resolvedUrl("keybinds_dump.lua").toString().replace(/^file:\/\//, ""))
    readonly property string _siblingHyprDir: decodeURIComponent(Qt.resolvedUrl("../../hypr").toString().replace(/^file:\/\//, ""))
    readonly property string _dataHyprDir: (Quickshell.env("XDG_DATA_HOME") || (Quickshell.env("HOME") + "/.local/share")) + "/mirai/hypr"
    readonly property string _configHyprDir: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/hypr"

    readonly property string _scannerPy: [
        "import json, os, re, subprocess, sys",
        "from pathlib import Path",
        "",
        "dump_script = sys.argv[1]",
        "candidates = [Path(p) for p in sys.argv[2:] if p]",
        "",
        "chosen_hypr = None",
        "chosen_kb = None",
        "for hdir in candidates:",
        "    kb = hdir / 'keybinds'",
        "    if kb.is_dir() and any(kb.glob('*.lua')):",
        "        chosen_hypr = hdir",
        "        chosen_kb = kb",
        "        break",
        "",
        "if chosen_kb is None:",
        "    print(json.dumps({'keybindsDir': '', 'categories': [], 'shortcuts': [], 'errors': ['No Hyprland keybinds directory found.']}))",
        "    sys.exit(0)",
        "",
        "order = []",
        "hyprland_lua = chosen_hypr / 'hyprland.lua'",
        "if hyprland_lua.is_file():",
        "    try:",
        "        txt = hyprland_lua.read_text(encoding='utf-8', errors='replace')",
        "        for m in re.finditer(r'require\\(\\s*[\"\\x27]keybinds\\.([A-Za-z0-9_\\-]+)[\"\\x27]\\s*\\)', txt):",
        "            stem = m.group(1)",
        "            if stem not in order:",
        "                order.append(stem)",
        "    except OSError:",
        "        pass",
        "",
        "all_files = {p.stem: p for p in chosen_kb.glob('*.lua') if p.is_file()}",
        "ordered_stems = [s for s in order if s in all_files] + sorted(s for s in all_files if s not in order)",
        "",
        "ICON_MAP = {",
        "    'tiling': 'window',",
        "    'multimedia': 'volumeHigh',",
        "    'utility': 'apps',",
        "    'mirai': 'palette',",
        "    'clipboard': 'clipboard',",
        "}",
        "",
        "KEY_MAP = {",
        "    'SUPER': 'Super',",
        "    'SHIFT': 'Shift',",
        "    'ALT': 'Alt',",
        "    'CTRL': 'Ctrl',",
        "    'CONTROL': 'Ctrl',",
        "    'RETURN': 'Enter',",
        "    'ESCAPE': 'Esc',",
        "    'SPACE': 'Space',",
        "    'TAB': 'Tab',",
        "    'PRINT': 'Print',",
        "    'GRAVE': '`',",
        "    'COMMA': ',',",
        "    'PERIOD': '.',",
        "    'LEFT': '←',",
        "    'RIGHT': '→',",
        "    'UP': '↑',",
        "    'DOWN': '↓',",
        "    'CODE:20': '-',",
        "    'CODE:21': '=',",
        "    'MOUSE_DOWN': 'Scroll ↓',",
        "    'MOUSE_UP': 'Scroll ↑',",
        "    'MOUSE:272': 'LMB',",
        "    'MOUSE:273': 'RMB',",
        "    'MOUSE:274': 'MMB',",
        "    'XF86AUDIORAISEVOLUME': 'Vol +',",
        "    'XF86AUDIOLOWERVOLUME': 'Vol -',",
        "    'XF86AUDIOMUTE': 'Mute',",
        "    'XF86AUDIOMICMUTE': 'Mic Mute',",
        "    'XF86MONBRIGHTNESSUP': 'Bright +',",
        "    'XF86MONBRIGHTNESSDOWN': 'Bright -',",
        "    'XF86AUDIONEXT': 'Next',",
        "    'XF86AUDIOPREV': 'Prev',",
        "    'XF86AUDIOPLAY': 'Play',",
        "    'XF86AUDIOPAUSE': 'Pause',",
        "    'XF86TOUCHPADTOGGLE': 'Touchpad',",
        "    'XF86TOUCHPADON': 'Touchpad On',",
        "    'XF86TOUCHPADOFF': 'Touchpad Off',",
        "    'XF86CALCULATOR': 'Calc',",
        "    'ALT_L': 'Alt L',",
        "    'ALT_R': 'Alt R',",
        "    'META_L': 'Meta L',",
        "    'META_R': 'Meta R',",
        "}",
        "",
        "MOD_KEYS = {'Super', 'Shift', 'Alt', 'Ctrl'}",
        "",
        "def pretty_token(tok):",
        "    t = tok.strip()",
        "    if not t:",
        "        return ''",
        "    up = t.upper()",
        "    if up in KEY_MAP:",
        "        return KEY_MAP[up]",
        "    if len(t) == 1 and t.isalpha():",
        "        return up",
        "    return t",
        "",
        "def cat_label(stem):",
        "    return stem.replace('-', ' ').replace('_', ' ').title()",
        "",
        "cmd = ['lua', dump_script, str(chosen_hypr)] + [f'{s}={all_files[s]}' for s in ordered_stems]",
        "proc = subprocess.run(cmd, capture_output=True, text=True)",
        "if proc.returncode != 0:",
        "    err = (proc.stderr or proc.stdout or 'Lua parser failed').strip()",
        "    print(json.dumps({'keybindsDir': str(chosen_kb), 'categories': [], 'shortcuts': [], 'errors': [err]}))",
        "    sys.exit(0)",
        "",
        "raw_data = json.loads(proc.stdout)",
        "raw_shortcuts = raw_data.get('shortcuts', [])",
        "errors = raw_data.get('errors', [])",
        "",
        "counts = {s: 0 for s in ordered_stems}",
        "enriched = []",
        "for item in raw_shortcuts:",
        "    cid = item.get('category', '')",
        "    counts[cid] = counts.get(cid, 0) + 1",
        "    raw_keys = item.get('keys', '')",
        "    tokens = [pretty_token(p) for p in raw_keys.split('+') if p.strip()]",
        "    key_parts = [{'label': lbl, 'isMod': lbl in MOD_KEYS} for lbl in tokens]",
        "    display_keys = ' + '.join(tokens)",
        "    enriched.append({",
        "        'category': cid,",
        "        'categoryLabel': cat_label(cid),",
        "        'keys': raw_keys,",
        "        'displayKeys': display_keys,",
        "        'keyParts': key_parts,",
        "        'description': item.get('description', ''),",
        "        'action': item.get('action', ''),",
        "        'submap': item.get('submap', ''),",
        "        'flags': item.get('flags', []),",
        "        'sourceFile': item.get('sourceFile', ''),",
        "        'line': item.get('line', 0),",
        "    })",
        "",
        "categories = [",
        "    {",
        "        'id': s,",
        "        'label': cat_label(s),",
        "        'icon': ICON_MAP.get(s, 'keyboard'),",
        "        'count': counts.get(s, 0),",
        "        'filePath': str(all_files[s]),",
        "    }",
        "    for s in ordered_stems",
        "]",
        "",
        "print(json.dumps({",
        "    'keybindsDir': str(chosen_kb),",
        "    'categories': categories,",
        "    'shortcuts': enriched,",
        "    'errors': errors,",
        "}))",
    ].join("\n")

    function refresh() {
        if (_scanProc.running) {
            return;
        }
        root.loading = true;
        root.errorMessage = "";
        _scanProc.command = [
            "python3", "-c", root._scannerPy,
            root._dumpScriptPath,
            root._siblingHyprDir,
            root._dataHyprDir,
            root._configHyprDir
        ];
        _scanProc.running = true;
    }

    property Process _scanProc: Process {
        id: scanProc
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                var raw = text.trim();
                if (!raw) {
                    root.errorMessage = "Failed to read Hyprland keybinds.";
                    return;
                }
                try {
                    var parsed = JSON.parse(raw);
                    root.keybindsDir = parsed.keybindsDir || "";
                    root.categories = Array.isArray(parsed.categories) ? parsed.categories : [];
                    root.shortcuts = Array.isArray(parsed.shortcuts) ? parsed.shortcuts : [];
                    if (Array.isArray(parsed.errors) && parsed.errors.length > 0) {
                        root.errorMessage = parsed.errors.join("; ");
                    }
                } catch (e) {
                    root.errorMessage = "Invalid keybind parser output.";
                    console.warn("[ShortcutsService] Parse error:", e);
                }
            }
        }
        stderr: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                var err = text.trim();
                if (err.length > 0 && root.shortcuts.length === 0) {
                    root.errorMessage = err;
                }
            }
        }
        onExited: function(exitCode) {
            root.loading = false;
            if (exitCode !== 0 && root.errorMessage.length === 0) {
                root.errorMessage = "Keybind parser exited with code " + exitCode;
            }
        }
    }

    Component.onCompleted: refresh()
}
