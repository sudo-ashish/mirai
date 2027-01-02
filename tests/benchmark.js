// Synthetic package index. No desktop session or network access required.
const fs = require("node:fs");
const vm = require("node:vm");
const model = vm.createContext({});
vm.runInContext(fs.readFileSync(process.argv[2] || "quickshell/modules/pkg/PackageModel.js", "utf8"), model);
const data = Array.from({length: 30000}, (_, i) =>
    (i % 2 ? "official\textra" : "aur\taur") + "\t" + (i % 3 ? "libfoo" : "foo") + "-" + i + "\t1").join("\n");
const index = model.parsePackageIndex(data);
const samples = [];
for (let i = 0; i < 15; i++) {
    const start = performance.now();
    for (const q of ["f", "fo", "foo", "foo-5", "foo-55"])
        model.filterPackages(index.items, index.byName, q, {}, [], "all", 120);
    if (i >= 3) samples.push(performance.now() - start);
}
samples.sort((a,b) => a-b);
console.log("Median time for five local queries over 30,000 packages (ms)", samples[6].toFixed(2));
