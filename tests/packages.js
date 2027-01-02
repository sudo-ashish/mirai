const assert = require("node:assert/strict");
const fs = require("node:fs");
const vm = require("node:vm");
const model = vm.createContext({});
vm.runInContext(fs.readFileSync("quickshell/modules/pkg/PackageModel.js", "utf8"), model);
const index = model.parsePackageIndex([
    "aur\taur\tfoo-git\t1",
    "official\textra\tlibfoo\t1",
    "official\tcore\tfoo\t2",
    "official\tcore\tfoo-bar\t1",
].join("\n"));
function search(q, scope = "all", max = 120) {
    return Array.from(model.filterPackages(index.items, index.byName, q, {}, [], scope, max), x => x.name);
}
assert.deepEqual(search("FOO"), ["foo", "foo-bar", "foo-git", "libfoo"]);
assert.deepEqual(search("foo", "aur"), ["foo-git"]);
assert.deepEqual(search("foo bar"), ["foo-bar"]);
assert.deepEqual(search("foo", "all", 1), ["foo"]);
assert.deepEqual(search("nonexistent"), []);
console.log("Package search checks passed");
const bt = vm.createContext({});
vm.runInContext(fs.readFileSync("quickshell/services/BluetoothDevices.js", "utf8"), bt);
const devices = bt.classify([
    {name: "AA:BB:CC:DD:EE:FF"}, {name: "Speaker"}, {paired: true, address: "a"},
    {connected: true, paired: true}, {bonded: true, address: "b"}
], "B");
assert.equal(devices.connected.length, 1);
assert.deepEqual(Array.from(devices.paired, d => d.address), ["b", "a"]);
assert.deepEqual(Array.from(devices.available, d => d.name), ["Speaker"]);
console.log("Bluetooth classification checks passed");
