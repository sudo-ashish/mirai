// Package Index Parsing, Lookup, and Ranking Model for Mirai App Installer

var CURATED_PACKAGES = [
    { name: "firefox", category: "Browser", description: "Fast, privacy-focused open source web browser by Mozilla" },
    { name: "chromium", category: "Browser", description: "Open-source web browser project powering Google Chrome" },
    { name: "brave-bin", category: "Browser", description: "Chromium-based browser with built-in ad and tracker blocking" },
    { name: "discord", category: "Chat", description: "Voice, video, and text communication platform" },
    { name: "telegram-desktop", category: "Chat", description: "Official desktop client for Telegram messaging" },
    { name: "obsidian", category: "Notes", description: "Extensible Markdown knowledge base and note-taking app" },
    { name: "libreoffice-fresh", category: "Office", description: "Full-featured open source office productivity suite" },
    { name: "neovim", category: "Dev", description: "Hyperextensible Vim-based terminal text editor" },
    { name: "visual-studio-code-bin", category: "Dev", description: "Visual Studio Code editor (official Microsoft build)" },
    { name: "vscodium-bin", category: "Dev", description: "Free/libre telemetry-free build of Visual Studio Code" },
    { name: "zed", category: "Dev", description: "High-performance GPU-accelerated code editor" },
    { name: "lazygit", category: "Dev", description: "Simple terminal UI for Git commands" },
    { name: "docker", category: "Dev", description: "Container runtime and image management platform" },
    { name: "kitty", category: "Terminal", description: "Fast, GPU-based terminal emulator" },
    { name: "ghostty", category: "Terminal", description: "Fast, native GPU-accelerated terminal emulator" },
    { name: "btop", category: "System", description: "Resource monitor showing processor, memory, disks, and network" },
    { name: "fastfetch", category: "System", description: "Fast, customizable system information tool" },
    { name: "vlc", category: "Media", description: "Multi-platform MPEG, DVD, and network media player" },
    { name: "mpv", category: "Media", description: "Minimalist command-line and GUI media player" },
    { name: "obs-studio", category: "Media", description: "Free, open source software for video recording and live streaming" },
    { name: "gimp", category: "Graphics", description: "GNU Image Manipulation Program for photo and raster editing" },
    { name: "inkscape", category: "Graphics", description: "Professional vector graphics editor" },
    { name: "spotify-launcher", category: "Media", description: "Official Rust-based client launcher for Spotify" },
    { name: "bitwarden", category: "Security", description: "Secure open-source password manager" },
    { name: "localsend-bin", category: "Utility", description: "Cross-platform local network file sharing app" },
    { name: "timeshift", category: "System", description: "System restore utility for BTRFS and RSYNC snapshots" },
    { name: "steam", category: "Gaming", description: "Valve's digital game distribution and Proton platform" }
];

function parsePackageIndex(rawTsv) {
    if (!rawTsv) return { items: [], byName: {} };
    var lines = rawTsv.split("\n");
    var items = [];
    var byName = {};
    for (var i = 0; i < lines.length; i++) {
        var line = lines[i];
        if (!line) continue;
        var tab1 = line.indexOf("\t");
        if (tab1 === -1) continue;
        var tab2 = line.indexOf("\t", tab1 + 1);
        if (tab2 === -1) continue;
        var tab3 = line.indexOf("\t", tab2 + 1);

        var src = line.substring(0, tab1);
        var repo = line.substring(tab1 + 1, tab2);
        var name = tab3 === -1 ? line.substring(tab2 + 1) : line.substring(tab2 + 1, tab3);
        var ver = tab3 === -1 ? "" : line.substring(tab3 + 1);
        if (!name) continue;

        var entry = {
            source: src,
            repo: repo,
            name: name,
            nameLower: name.toLowerCase(),
            version: ver
        };
        items.push(entry);
        // Prefer official entry when same name exists in multiple places
        if (!byName[name] || (byName[name].source !== "official" && src === "official")) {
            byName[name] = entry;
        }
    }
    return { items: items, byName: byName };
}

function getCuratedPackages(byName, installedMap, sourceFilter) {
    var out = [];
    var scope = sourceFilter || "all";
    var map = byName || {};
    var inst = installedMap || {};

    for (var i = 0; i < CURATED_PACKAGES.length; i++) {
        var c = CURATED_PACKAGES[i];
        var idxItem = map[c.name];
        var src = idxItem ? idxItem.source : (c.name.endsWith("-bin") ? "aur" : "official");
        var repo = idxItem ? idxItem.repo : src;
        var ver = idxItem ? (idxItem.version || "") : "";
        var isInst = Boolean(inst[c.name] === true);

        if (scope === "official" && src !== "official") continue;
        if (scope === "aur" && src !== "aur") continue;
        if (scope === "installed" && !isInst) continue;

        out.push({
            source: src,
            repo: repo,
            name: c.name,
            version: ver,
            description: c.description,
            category: c.category,
            installed: isInst
        });
    }
    return out;
}

function filterInstalledList(installedList, byName, query, maxResults) {
    var list = installedList || [];
    var map = byName || {};
    var limit = maxResults || 250;
    var q = String(query || "").toLowerCase().trim();
    var tokens = q ? q.split(/\s+/).filter(Boolean) : [];
    var results = [];

    for (var i = 0; i < list.length; i++) {
        var name = list[i];
        if (!name) continue;
        var nl = name.toLowerCase();

        if (tokens.length > 0) {
            var matched = true;
            for (var t = 0; t < tokens.length; t++) {
                if (nl.indexOf(tokens[t]) === -1) {
                    matched = false;
                    break;
                }
            }
            if (!matched) continue;
        }

        var idxItem = map[name];
        results.push({
            source: idxItem ? idxItem.source : "local",
            repo: idxItem ? idxItem.repo : "installed",
            name: name,
            version: idxItem ? (idxItem.version || "") : "",
            description: "",
            category: "",
            installed: true
        });
        if (results.length >= limit) break;
    }
    return results;
}

function filterPackages(items, byName, query, installedMap, installedList, sourceFilter, maxResults) {
    var scope = sourceFilter || "all";
    var q = String(query || "").toLowerCase().trim();

    if (scope === "installed") {
        return filterInstalledList(installedList, byName, q, maxResults || 250);
    }

    if (!q) {
        return getCuratedPackages(byName, installedMap, scope);
    }

    if (!items || items.length === 0) return [];
    var tokens = q.split(/\s+/).filter(Boolean);
    if (tokens.length === 0) return [];

    var numTokens = tokens.length;
    var singleToken = numTokens === 1;
    var t0 = tokens[0];
    var limit = maxResults || 120;
    var inst = installedMap || {};

    var exactOff = [];
    var exactAur = [];
    var prefixOff = [];
    var prefixAur = [];
    var subOff = [];
    var subAur = [];

    for (var i = 0; i < items.length; i++) {
        var item = items[i];
        if (scope === "official" && item.source !== "official") continue;
        if (scope === "aur" && item.source !== "aur") continue;

        var nl = item.nameLower || item.name.toLowerCase();
        var isOff = item.source === "official";

        if (nl === q) {
            if (isOff) exactOff.push(item);
            else exactAur.push(item);
        } else if (nl.startsWith(q)) {
            if (isOff) prefixOff.push(item);
            else prefixAur.push(item);
        } else {
            if (prefixOff.length + prefixAur.length >= limit) continue;

            var matched = false;
            if (singleToken) {
                matched = (nl.indexOf(t0) !== -1);
            } else {
                matched = true;
                for (var t = 0; t < numTokens; t++) {
                    if (nl.indexOf(tokens[t]) === -1) {
                        matched = false;
                        break;
                    }
                }
            }
            if (matched) {
                if (isOff) {
                    if (subOff.length < limit * 2) subOff.push(item);
                } else {
                    if (subAur.length < limit * 2) subAur.push(item);
                }
            }
        }
    }

    function sortTie(a, b) {
        var diff = a.name.length - b.name.length;
        return diff !== 0 ? diff : a.name.localeCompare(b.name);
    }

    exactOff.sort(sortTie);
    exactAur.sort(sortTie);
    prefixOff.sort(sortTie);
    prefixAur.sort(sortTie);
    subOff.sort(sortTie);
    subAur.sort(sortTie);

    var ranked = exactOff.concat(exactAur, prefixOff, prefixAur, subOff, subAur);
    if (ranked.length > limit) {
        ranked = ranked.slice(0, limit);
    }

    var results = [];
    for (var j = 0; j < ranked.length; j++) {
        var r = ranked[j];
        results.push({
            source: r.source,
            repo: r.repo,
            name: r.name,
            version: r.version || "",
            description: "",
            category: "",
            installed: Boolean(inst[r.name] === true)
        });
    }
    return results;
}
