// Helper functions for Launcher search, actions, and history management

function normalizeText(text) {
    return String(text || "").toLowerCase().trim();
}

var KNOWN_ICON_MAP = {
    "antigravity": "file:///usr/share/pixmaps/antigravity.png",
    "antigravity-ide": "file:///usr/share/pixmaps/antigravity-ide.png",
    "antigravity-ide-url-handler": "file:///usr/share/pixmaps/antigravity-ide.png",
    "pinentry": "file:///usr/share/pixmaps/pinentry.png",
    "spotify-launcher": "file:///usr/share/pixmaps/spotify-launcher.png",
    "network-wired": "file:///usr/share/icons/Adwaita/symbolic/devices/network-wired-symbolic.svg",
    "multimedia-photo-viewer": "file:///usr/share/icons/Adwaita/symbolic/categories/applications-multimedia-symbolic.svg"
};

var DYNAMIC_ICON_MAP = {};

function setDynamicIconMap(map) {
    if (map && typeof map === "object") {
        DYNAMIC_ICON_MAP = map;
    }
}

function hasIconMap() {
    return Object.keys(DYNAMIC_ICON_MAP).length > 0;
}

function resolveIcon(icon, id, iconMap) {
    var map = (iconMap && typeof iconMap === "object") ? iconMap : DYNAMIC_ICON_MAP;
    if (!icon || icon === "") {
        if (id) {
            var idClean = String(id).replace(/\.desktop$/i, "").toLowerCase();
            if (map[idClean]) return map[idClean];
            var dotIdx = idClean.lastIndexOf(".");
            if (dotIdx >= 0 && dotIdx + 1 < idClean.length) {
                var idShort = idClean.slice(dotIdx + 1);
                if (map[idShort]) return map[idShort];
            }
        }
        return "";
    }
    var s = String(icon).trim();
    if (s.startsWith("file://") || s.startsWith("image://")) return s;
    if (s.startsWith("/")) return "file://" + s;

    var cleaned = s.replace(/\.(png|svgz?|xpm|ico)$/i, "");
    var lower = cleaned.toLowerCase();
    var nonSym = lower.endsWith("-symbolic") ? lower.slice(0, -9) : "";

    // 1. Explicit static overrides
    if (KNOWN_ICON_MAP[lower]) return KNOWN_ICON_MAP[lower];
    if (KNOWN_ICON_MAP[cleaned]) return KNOWN_ICON_MAP[cleaned];

    // 2. Dynamic XDG filesystem icon map (prefers full-color + inherited themes + Flatpak)
    if (map[lower]) return map[lower];
    if (map[cleaned]) return map[cleaned];
    if (nonSym && map[nonSym]) return map[nonSym];
    if (id) {
        var idClean2 = String(id).replace(/\.desktop$/i, "").toLowerCase();
        if (map[idClean2]) return map[idClean2];
        var idRaw = String(id).replace(/\.desktop$/i, "");
        if (map[idRaw]) return map[idRaw];
        var dotIdx2 = idClean2.lastIndexOf(".");
        if (dotIdx2 >= 0 && dotIdx2 + 1 < idClean2.length) {
            var idShort2 = idClean2.slice(dotIdx2 + 1);
            if (map[idShort2]) return map[idShort2];
        }
    }

    // 3. Fallback to Quickshell theme provider
    return "image://icon/" + cleaned;
}

var BUILTIN_ACTIONS = [
    {
        id: "act-settings",
        name: "Settings",
        type: "action",
        iconGlyph: "tune",
        category: "System",
        cmd: "mirai settings toggle",
        keywords: ["settings", "preferences", "config", "control", "appearance"]
    },
    {
        id: "act-shortcuts",
        name: "Keyboard Shortcuts",
        type: "action",
        iconGlyph: "keyboard",
        category: "System",
        cmd: "mirai settings shortcuts",
        keywords: ["shortcuts", "keybinds", "hotkeys", "keys", "hyprland"]
    },
    {
        id: "act-pkg",
        name: "App Installer",
        type: "action",
        iconGlyph: "package",
        category: "System",
        cmd: "mirai pkg open",
        keywords: ["packages", "install", "app", "installer", "software", "pacman", "aur", "yay", "remove"]
    },
    {
        id: "act-vol-50",
        name: "Set volume to 50",
        type: "action",
        iconGlyph: "tune",
        category: "Audio",
        cmd: "wpctl set-volume @DEFAULT_AUDIO_SINK@ 0.50",
        keywords: ["volume", "sound", "audio", "speaker", "50", "set volume"]
    },
    {
        id: "act-dnd",
        name: "Turn on do not disturb",
        type: "action",
        iconGlyph: "phone",
        category: "System",
        cmd: "mirai notify dnd",
        keywords: ["dnd", "do not disturb", "notifications", "silent", "quiet"]
    },
    {
        id: "act-vol-100",
        name: "Set volume to 100",
        type: "action",
        iconGlyph: "volumeHigh",
        category: "Audio",
        cmd: "wpctl set-volume @DEFAULT_AUDIO_SINK@ 1.0",
        keywords: ["volume", "sound", "audio", "max", "100", "loud"]
    },
    {
        id: "act-dnd-off",
        name: "Turn off do not disturb",
        type: "action",
        iconGlyph: "bell",
        category: "System",
        cmd: "mirai notify dnd",
        keywords: ["dnd", "notifications", "sound", "resume"]
    },
    {
        id: "act-lock",
        name: "Lock screen",
        type: "action",
        iconGlyph: "lock",
        category: "System",
        cmd: "loginctl lock-session || hyprlock",
        keywords: ["lock", "screen", "session", "sleep"]
    },
    {
        id: "act-theme",
        name: "Theme Switcher",
        type: "action",
        iconGlyph: "palette",
        category: "Appearance",
        cmd: "mirai theme toggle",
        keywords: ["theme", "style", "colors", "appearance"]
    },
    {
        id: "act-wallpaper",
        name: "Wallpaper Picker",
        type: "action",
        iconGlyph: "wallpaper",
        category: "Desktop",
        cmd: "mirai wallpaper toggle",
        keywords: ["wallpaper", "background", "image", "photo"]
    },
    {
        id: "act-shelf",
        name: "Toggle Shelf",
        type: "action",
        iconGlyph: "folder",
        category: "Files",
        cmd: "mirai shelf toggle",
        keywords: ["shelf", "drop", "staging", "dnd", "drag", "files", "tray"]
    },
    {
        id: "act-clipboard",
        name: "Clipboard History",
        type: "action",
        iconGlyph: "clipboard",
        category: "Utility",
        cmd: "mirai clipboard toggle",
        keywords: ["clipboard", "copy", "paste", "history", "snippets", "wl-clipboard"]
    },
    {
        id: "act-terminal",
        name: "Open Terminal",
        type: "action",
        iconGlyph: "terminal",
        category: "System",
        cmd: "mirai terminal",
        keywords: ["terminal", "console", "shell", "alacritty", "kitty", "bash", "zsh"]
    },
    {
        id: "act-screenshot",
        name: "Take Screenshot",
        type: "action",
        iconGlyph: "screenshot",
        category: "Utility",
        cmd: "mirai screenshot region",
        keywords: ["screenshot", "snip", "capture", "screen", "area"]
    },
    {
        id: "act-reboot",
        name: "Restart system",
        type: "action",
        iconGlyph: "reboot",
        category: "Power",
        cmd: "systemctl reboot",
        keywords: ["reboot", "restart", "system"]
    },
    {
        id: "act-shutdown",
        name: "Shut down system",
        type: "action",
        iconGlyph: "power",
        category: "Power",
        cmd: "systemctl poweroff",
        keywords: ["shutdown", "power", "turn off", "halt"]
    }
];

function getAppCategory(app) {
    if (!app) return "App";
    var raw = "";
    try {
        if (app.categories) {
            if (Array.isArray(app.categories)) raw = app.categories.join(" ").toLowerCase();
            else raw = String(app.categories).toLowerCase();
        }
    } catch (e) {}

    var id = String(app.id || "").toLowerCase();
    var name = String(app.name || "").toLowerCase();
    var generic = String(app.genericName || "").toLowerCase();
    var comment = String(app.comment || "").toLowerCase();
    var all = raw + " " + id + " " + name + " " + generic + " " + comment;

    if (all.indexOf("setting") !== -1 || all.indexOf("preference") !== -1 || all.indexOf("system") !== -1 ||
        all.indexOf("config") !== -1 || all.indexOf("monitor") !== -1 || all.indexOf("terminal") !== -1 ||
        all.indexOf("nautilus") !== -1 || all.indexOf("files") !== -1 || all.indexOf("pavucontrol") !== -1 ||
        all.indexOf("btop") !== -1 ||
        all.indexOf("store") !== -1 || all.indexOf("hardware") !== -1) {
        return "System";
    }
    return "App";
}

function formatRelativeTime(ts, now) {
    if (!ts || isNaN(ts) || ts <= 0) return "";
    var current = now || Date.now();
    var diffMs = current - ts;
    if (diffMs < 0) diffMs = 0;
    var diffSec = Math.floor(diffMs / 1000);
    var diffMin = Math.floor(diffSec / 60);
    var diffHours = Math.floor(diffMin / 60);
    var diffDays = Math.floor(diffHours / 24);

    if (diffMin < 1) return "just now";
    if (diffMin < 60) return diffMin + (diffMin === 1 ? " minute ago" : " minutes ago");
    if (diffHours < 24) return diffHours + (diffHours === 1 ? " hour ago" : " hours ago");
    if (diffDays < 30) return diffDays + (diffDays === 1 ? " day ago" : " days ago");
    var diffMonths = Math.floor(diffDays / 30);
    return diffMonths + (diffMonths === 1 ? " month ago" : " months ago");
}

function filterAll(apps, query, historyMap, iconMap) {
    if (iconMap && typeof iconMap === "object" && Object.keys(iconMap).length > 0) {
        DYNAMIC_ICON_MAP = iconMap;
    }
    var raw = String(query || "");
    var rawTrimmed = raw.trim();
    var isAction = rawTrimmed.startsWith(">");
    var history = historyMap || {};
    var now = Date.now();
    var allItems = [];

    if (isAction) {
        // Action Mode: trigger with > or > <search>
        var actionTerm = rawTrimmed.replace(/^>\s*/, "").toLowerCase();

        for (var a = 0; a < BUILTIN_ACTIONS.length; a++) {
            var act = BUILTIN_ACTIONS[a];
            var actLastUsed = history[act.id] || 0;
            var actMeta = "";

            if (actLastUsed) {
                actMeta = formatRelativeTime(actLastUsed, now) + " • " + act.category;
            } else {
                actMeta = "Action • " + act.category;
            }

            var actScore = 0;
            if (!actionTerm) {
                if (history[act.id]) {
                    actScore = 10000 + Math.max(0, 5000 - Math.floor((now - history[act.id]) / 60000));
                } else {
                    actScore = 1000 - a * 10;
                }
            } else {
                var actNameLower = act.name.toLowerCase();
                var actKeywordsLower = (act.keywords || []).join(" ").toLowerCase();
                var actCategoryLower = String(act.category || "").toLowerCase();

                if (actNameLower === actionTerm) actScore += 2000;
                else if (actNameLower.startsWith(actionTerm)) actScore += 1000;
                else if (actNameLower.indexOf(actionTerm) !== -1) actScore += 500;
                else if (actKeywordsLower.indexOf(actionTerm) !== -1) actScore += 300;
                else if (actCategoryLower.indexOf(actionTerm) !== -1) actScore += 150;

                if (actScore > 0 && history[act.id]) {
                    actScore += 50;
                }
            }

            if (actScore > 0) {
                allItems.push({
                    type: "action",
                    id: act.id,
                    name: act.name,
                    icon: "",
                    iconGlyph: act.iconGlyph,
                    category: act.category,
                    metaText: actMeta,
                    score: actScore,
                    lastUsed: actLastUsed,
                    entry: null,
                    cmd: act.cmd
                });
            }
        }
    } else {
        // Normal Apps Mode: only show and search desktop applications
        var q = normalizeText(query);

        if (apps && apps.length) {
            for (var i = 0; i < apps.length; i++) {
                var app = apps[i];
                if (!app || app.noDisplay) continue;

                var name = String(app.name || app.id || "").trim();
                if (!name) continue;

                var id = String(app.id || "").trim();
                var category = getAppCategory(app);
                var lastUsed = history[id] || 0;

                var metaText = lastUsed ? (formatRelativeTime(lastUsed, now) + " • " + category) : category;

                var keywords = "";
                try {
                    if (app.keywords && Array.isArray(app.keywords)) {
                        keywords = app.keywords.join(" ");
                    }
                } catch (e) {}

                var generic = String(app.genericName || "").trim();
                var comment = String(app.comment || "").trim();

                var score = 0;
                if (!q) {
                    if (history[id]) {
                        score = 10000 + Math.max(0, 5000 - Math.floor((now - history[id]) / 60000));
                    } else {
                        score = 100;
                    }
                } else {
                    var nameLower = name.toLowerCase();
                    var idLower = id.toLowerCase();
                    var genericLower = generic.toLowerCase();
                    var commentLower = comment.toLowerCase();
                    var keywordsLower = keywords.toLowerCase();

                    if (nameLower === q) score += 2000;
                    else if (nameLower.startsWith(q)) score += 1000;
                    else if (nameLower.indexOf(q) !== -1) score += 500;
                    else if (idLower.startsWith(q)) score += 400;
                    else if (idLower.indexOf(q) !== -1) score += 250;
                    else if (genericLower.indexOf(q) !== -1) score += 150;
                    else if (keywordsLower.indexOf(q) !== -1) score += 100;
                    else if (commentLower.indexOf(q) !== -1) score += 50;

                    var words = nameLower.split(/[\s\-_]+/);
                    var acronym = "";
                    for (var w = 0; w < words.length; w++) {
                        if (words[w]) acronym += words[w].charAt(0);
                    }
                    if (acronym.indexOf(q) !== -1) score += 80;

                    if (score > 0 && history[id]) {
                        score += 50;
                    }
                }

                if (score > 0) {
                    allItems.push({
                        type: "app",
                        id: id,
                        name: name,
                        icon: resolveIcon(app.icon, id, iconMap),
                        iconGlyph: "",
                        category: category,
                        metaText: metaText,
                        score: score,
                        lastUsed: lastUsed,
                        entry: app,
                        cmd: ""
                    });
                }
            }
        }
    }

    allItems.sort(function(itemA, itemB) {
        if (itemB.score !== itemA.score) {
            return itemB.score - itemA.score;
        }
        return itemA.name.localeCompare(itemB.name);
    });

    return allItems;
}
