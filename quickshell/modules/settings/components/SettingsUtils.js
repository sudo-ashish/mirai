.pragma library

function matchesQuery(searchQuery, pageKeywords, text) {
    var q = String(searchQuery || "").trim().toLowerCase();
    if (q.length === 0 || String(pageKeywords || "").toLowerCase().indexOf(q) !== -1) {
        return false;
    }
    return String(text || "").toLowerCase().indexOf(q) !== -1;
}
