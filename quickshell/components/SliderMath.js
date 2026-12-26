.pragma library

function closestStopIndex(stops, liveValue) {
    if (!stops || stops.length === 0) return 0;
    var rounded = Math.round(liveValue);
    var idx = stops.indexOf(rounded);
    if (idx >= 0) return idx;
    var best = 0;
    var bestDiff = 1e9;
    for (var i = 0; i < stops.length; i++) {
        var diff = Math.abs(stops[i] - liveValue);
        if (diff < bestDiff) {
            bestDiff = diff;
            best = i;
        }
    }
    return best;
}

function progressRatio(liveValue, from, to) {
    var range = Math.max(0.001, to - from);
    return Math.max(0.0, Math.min(1.0, (liveValue - from) / range));
}

function steppedDotX(index, count, usableWidth, inset, dotSize) {
    var half = (dotSize || 0) / 2;
    if (count <= 1) return inset - half;
    var ratio = index / (count - 1);
    return Math.round(inset + (ratio * usableWidth) - half);
}

function snappedValue(stops, pct) {
    var count = stops.length;
    if (count <= 1) return stops[0];
    var nearestIdx = Math.round(Math.max(0.0, Math.min(1.0, pct)) * (count - 1));
    return stops[nearestIdx];
}
