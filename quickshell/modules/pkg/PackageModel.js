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
            nameNorm: name.toLowerCase().replace(/[_-]+/g, " "),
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
    var qNorm = q.replace(/[-_\s]+/g, " ").trim();
    var tokens = qNorm ? qNorm.split(" ").filter(Boolean) : [];
    var results = [];

    for (var i = 0; i < list.length; i++) {
        var name = list[i];
        if (!name) continue;
        var nl = name.toLowerCase();
        var nlNorm = nl.replace(/[_-]+/g, " ");

        if (tokens.length > 0) {
            var matched = true;
            for (var t = 0; t < tokens.length; t++) {
                if (nlNorm.indexOf(tokens[t]) === -1) {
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
    var qNorm = q.replace(/[-_\s]+/g, " ").trim();
    var tokens = qNorm ? qNorm.split(" ").filter(Boolean) : [];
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
    var phraseOff = [];
    var phraseAur = [];
    var subOff = [];
    var subAur = [];

    for (var i = 0; i < items.length; i++) {
        var item = items[i];
        if (scope === "official" && item.source !== "official") continue;
        if (scope === "aur" && item.source !== "aur") continue;

        var nl = item.nameLower || item.name.toLowerCase();
        var nlNorm = item.nameNorm || nl.replace(/[_-]+/g, " ");
        var isOff = item.source === "official";

        if (nl === q || nlNorm === qNorm) {
            if (isOff) exactOff.push(item);
            else exactAur.push(item);
        } else if (nl.startsWith(q) || nlNorm.startsWith(qNorm)) {
            if (isOff) prefixOff.push(item);
            else prefixAur.push(item);
        } else {
            if (prefixOff.length + prefixAur.length >= limit) continue;

            var matched = false;
            if (singleToken) {
                matched = (nl.indexOf(t0) !== -1 || nlNorm.indexOf(t0) !== -1);
            } else {
                matched = true;
                for (var t = 0; t < numTokens; t++) {
                    if (nlNorm.indexOf(tokens[t]) === -1) {
                        matched = false;
                        break;
                    }
                }
            }
            if (matched) {
                var isPhrase = (nl.indexOf(q) !== -1 || nlNorm.indexOf(qNorm) !== -1);
                if (isPhrase) {
                    if (isOff) {
                        if (phraseOff.length < limit * 4) phraseOff.push(item);
                    } else {
                        if (phraseAur.length < limit * 4) phraseAur.push(item);
                    }
                } else {
                    if (isOff) {
                        if (subOff.length < limit * 8) subOff.push(item);
                    } else {
                        if (subAur.length < limit * 8) subAur.push(item);
                    }
                }
            }
        }
    }

    function sortTie(a, b) {
        var aExact = ((a.nameLower || a.name.toLowerCase()).indexOf(q) !== -1) ? 0 : 1;
        var bExact = ((b.nameLower || b.name.toLowerCase()).indexOf(q) !== -1) ? 0 : 1;
        if (aExact !== bExact) return aExact - bExact;
        var diff = a.name.length - b.name.length;
        return diff !== 0 ? diff : a.name.localeCompare(b.name);
    }

    // Buckets are already in priority order. Skip lower ranks once the page is full.
    var groups = [exactOff, exactAur, prefixOff, prefixAur, phraseOff, phraseAur, subOff, subAur];
    var ranked = [];
    for (var g = 0; g < groups.length && ranked.length < limit; g++) {
        var group = groups[g];
        group.sort(sortTie);
        for (var k = 0; k < group.length && ranked.length < limit; k++)
            ranked.push(group[k]);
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
