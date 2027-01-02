.pragma library

// Route, page, label, icon, group and searchable controls (label to row keyword).
var pages = [
    ["appearance", "Appearance", "Appearance", "palette", "Personalization", {
        "Text size":"text", "Interface font":"body", "Monospace font":"mono", "Icon pack":"icon pack",
        "Blur and opacity":"blur", "Clock style":"clock", "Top bar":"top bar", "Battery indicator":"battery",
        "Password border":"polkit"
    }],
    ["appearance/theme", "Theme", "Themes", "palette", "", {"Colors":"palette"}],
    ["appearance/wallpaper", "Wallpaper", "Wallpapers", "wallpaper", "", {"Background":"image"}],
    ["network", "Network", "Network", "wifi", "Connectivity", {"Wi-Fi and Ethernet":"wifi", "DNS resolver":"dns"}],
    ["bluetooth", "Bluetooth", "Bluetooth", "bluetooth", "", {"Scan devices":"scan", "Auto connect":"trust"}],
    ["audio", "Audio", "Audio", "volumeHigh", "Hardware", {"Output volume":"speaker", "Volume limit":"limit", "Microphone":"mic"}],
    ["displays", "Displays", "Displays", "display", "", {"Brightness":"brightness", "Scaling and resolution":"dpi", "Refresh rate":"hz"}],
    ["shortcuts", "Shortcuts", "Shortcuts", "keyboard", "System", {"Keyboard shortcuts":"keybinds"}],
    ["system", "System", "System", "tune", "", {
        "Power profile":"performance", "Do not disturb":"dnd", "Touchpad":"touchpad", "Clipboard history":"clipboard",
        "Staging shelf":"shelf", "Session and logout":"lock", "Restart and shutdown":"reboot", "Reload shell":"reload",
        "Live resources":"cpu"
    }],
    ["about", "About", "About", "info", "", {"Software updates":"update", "System information":"version", "Update logs":"logs"}]
].map(function(p) {
    return {id:p[0], pinned:p[0] === "about", file:"pages/" + p[1] + "Page.qml", label:p[2], icon:p[3], group:p[4], controls:p[5]}
})

function lookup(route) {
    return pages.find(p => p.id === route)
}

function results(query) {
    const q = query.trim().toLowerCase()
    const rows = []
    for (const page of pages) {
        if (!q && page.pinned) continue
        if (!q || page.label.toLowerCase().includes(q))
            rows.push(page)
        if (!q) continue
        for (const label in page.controls) {
            const keyword = page.controls[label]
            if ((label.toLowerCase() + " " + keyword).includes(q))
                rows.push({id:page.id, icon:page.icon, label:label, category:page.label, keyword:keyword})
        }
    }
    return rows
}
