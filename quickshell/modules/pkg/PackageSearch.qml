import QtQuick
import Quickshell
import Quickshell.Io
import "../../services"
import "PackageModel.js" as PackageModel

Scope {
    id: root
    required property string searchQuery
    required property string sourceFilter
    signal descriptionFound(string name, string description)
    readonly property alias results: resultsModel
    readonly property string indexFilePath: MiraiPaths.cache + "/mirai/pkg-index.tsv"
    property var pkgIndexList: []
    property var pkgByName: ({})
    property bool isIndexing: false
    property bool isSyncingIndex: false
    property bool isSearchingOnline: false
    property bool _pendingOnlineRestart: false
    property int _searchGen: 0

    ListModel {
        id: resultsModel
    }

    Timer {
        id: localSearch
        interval: 90
        onTriggered: root.refreshResults()
    }

    function schedule() {
        root._searchGen++
        onlineSearchDebounce.stop()
        localSearch.restart()
    }

    function submit() {
        if (localSearch.running) root.refreshResults()
        if (onlineSearchDebounce.running) {
            onlineSearchDebounce.stop()
            onlineSearchDebounce.triggered()
        }
    }

    // =========================================================================
    // Index Sync & Local File Loader
    // =========================================================================
    function ensureIndexLoaded() {
        if (root.pkgIndexList.length === 0 && !indexEnsureProc.running) {
            root.isIndexing = true;
            indexEnsureProc.running = true;
        } else {
            root.refreshResults();
        }
    }

    function syncIndexNow() {
        if (root.isSyncingIndex || syncProc.running) return;
        root.isSyncingIndex = true;
        syncProc.running = true;
    }

    Process {
        id: indexEnsureProc
        command: ["mirai-pkg", "index"]
        onExited: {
            if (indexFile.path === root.indexFilePath) {
                indexFile.reload();
            } else {
                indexFile.path = root.indexFilePath;
            }
        }
    }

    Process {
        id: syncProc
        command: ["mirai-pkg", "sync", "--force"]
        onExited: {
            root.isSyncingIndex = false;
            if (indexFile.path === root.indexFilePath) {
                indexFile.reload();
            } else {
                indexFile.path = root.indexFilePath;
            }
            PackageService.refreshInstalledPackages();
        }
    }

    FileView {
        id: indexFile
        path: ""
        watchChanges: false
        preload: true
        printErrors: false

        onLoaded: {
            const parsed = PackageModel.parsePackageIndex(text());
            root.pkgIndexList = parsed.items;
            root.pkgByName = parsed.byName;
            root.isIndexing = false;
            root.refreshResults();
        }

        onLoadFailed: {
            root.isIndexing = false;
            root.refreshResults();
        }
    }

    // =========================================================================
    // Search & Result Filtering
    // =========================================================================
    function refreshResults() {
        localSearch.stop();
        root._searchGen += 1;
        onlineSearchDebounce.stop();
        if (onlineSearchProc.running) {
            onlineSearchProc.running = false;
        }
        root.isSearchingOnline = false;

        const q = root.searchQuery.trim();
        const matches = PackageModel.filterPackages(
            root.pkgIndexList,
            root.pkgByName,
            q,
            PackageService.installedMap,
            PackageService.installedList,
            root.sourceFilter,
            root.sourceFilter === "installed" ? 250 : 120
        );

        if (resultsModel.count > matches.length) resultsModel.remove(matches.length, resultsModel.count - matches.length);
        for (let i = 0; i < matches.length; i++) {
            const item = matches[i];
            const row = {
                name: item.name,
                source: item.source,
                repo: item.repo,
                version: item.version || "",
                description: item.description || "",
                category: item.category || ""
            };
            if (i >= resultsModel.count) {
                resultsModel.append(row);
            } else {
                const old = resultsModel.get(i);
                if (Object.keys(row).some(key => old[key] !== row[key])) resultsModel.set(i, row);
            }
        }

        if (q.length >= 3 && root.sourceFilter !== "installed") {
            onlineSearchDebounce.restart();
        }
    }

    Timer {
        id: onlineSearchDebounce
        interval: 320
        repeat: false
        onTriggered: {
            const q = root.searchQuery.trim();
            if (q.length < 3 || root.sourceFilter === "installed") return;
            if (onlineSearchProc.running) {
                root._pendingOnlineRestart = true;
                onlineSearchProc.running = false;
                return;
            }
            root._pendingOnlineRestart = false;
            root.isSearchingOnline = true;
            onlineSearchProc.command = ["mirai-pkg", "search", "--gen", String(root._searchGen), q];
            onlineSearchProc.running = true;
        }
    }

    Process {
        id: onlineSearchProc
        stdout: SplitParser {
            onRead: line => {
                if (!line || line.trim().length === 0) return;
                try {
                    const item = JSON.parse(line);
                    if (!item || !item.name || item.gen !== root._searchGen) return;
                    if (root.sourceFilter === "official" && item.source !== "official") return;
                    if (root.sourceFilter === "aur" && item.source !== "aur") return;

                    for (let i = 0; i < resultsModel.count; i++) {
                        if (resultsModel.get(i).name === item.name) {
                            if (item.description) {
                                resultsModel.setProperty(i, "description", item.description);
                            }
                            if (item.version && !resultsModel.get(i).version) {
                                resultsModel.setProperty(i, "version", item.version);
                            }
                            if (item.description) root.descriptionFound(item.name, item.description)
                            return;
                        }
                    }

                    if (resultsModel.count < 140) {
                        resultsModel.append({
                            name: item.name,
                            source: item.source || "official",
                            repo: item.repo || item.source || "official",
                            version: item.version || "",
                            description: item.description || "",
                            category: ""
                        });
                    }
                } catch (e) { }
            }
        }
        onExited: {
            if (root._pendingOnlineRestart) {
                root._pendingOnlineRestart = false;
                onlineSearchDebounce.restart();
            } else {
                root.isSearchingOnline = false;
            }
        }
    }
}
