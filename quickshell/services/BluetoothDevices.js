function hasName(device) {
    if (String(device.deviceName || "").trim()) return true;
    const name = String(device.name || "").trim();
    return name.length > 0 && !/^([0-9A-Fa-f]{2}[:-]){5}[0-9A-Fa-f]{2}$/.test(name);
}

function classify(devices, lastAddress) {
    const result = {connected: [], paired: [], available: []};
    for (let i = 0; i < devices.length; i++) {
        const device = devices[i];
        if (!device) continue;
        if (device.connected) {
            result.connected.push(device);
        } else if (device.paired || device.bonded) {
            if (lastAddress && String(device.address || "").toUpperCase() === lastAddress)
                result.paired.unshift(device);
            else
                result.paired.push(device);
        } else if (hasName(device)) {
            result.available.push(device);
        }
    }
    return result;
}
