pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root

    // =========================================================================
    // Package Operation State (Install / Remove)
    // =========================================================================
    property bool isBusy: false
    readonly property bool isInstalling: isBusy && activeAction === "install"
    readonly property bool isRemoving: isBusy && activeAction === "remove"
    property string activeAction: "" // "", "install", "remove"
    property bool installSuccess: false
    property bool installFailed: false
    property string activePackage: ""
    property int activeExitCode: 0
    property string status: "idle" // "idle", "running", "success", "failed"

    property ListModel logModel: ListModel { id: lModel }

    function _appendLog(line) {
        if (!line || line.length === 0) return;
        if (lModel.count >= 600) {
            lModel.remove(0, 50);
        }
        lModel.append({ text: line });
    }

    // Process to run yay install/remove via mirai-pkg
    property Process _installProc: Process {
        id: installProc
        running: false

        stdout: SplitParser {
            onRead: line => root._appendLog(line)
        }

        stderr: SplitParser {
            onRead: line => root._appendLog(line)
        }

        onExited: (exitCode) => {
            var wasRemove = root.activeAction === "remove";
            var pkg = root.activePackage;
            root.isBusy = false;
            root.activeExitCode = exitCode;
            if (exitCode === 0) {
                root.installSuccess = true;
                root.installFailed = false;
                root.status = "success";

                var updated = Object.assign({}, root.installedMap || {});
                if (wasRemove) {
                    delete updated[pkg];
                    root.installedMap = updated;
                    root.installedList = (root.installedList || []).filter(function(p) { return p !== pkg; });
                    root.packageRemoved(pkg);
                } else if (pkg) {
                    updated[pkg] = true;
                    root.installedMap = updated;
                    if (!root.installedList || root.installedList.indexOf(pkg) === -1) {
                        var nextList = (root.installedList || []).slice();
                        nextList.push(pkg);
                        nextList.sort();
                        root.installedList = nextList;
                    }
                    root.packageInstalled(pkg);
                }

                Quickshell.execDetached(["touch", root.pkgStampPath]);
                root.refreshInstalledPackages();
            } else {
                root.installSuccess = false;
                root.installFailed = true;
                root.status = "failed";
                root.packageFailed(pkg, exitCode);
            }
        }
    }

    signal packageInstalled(string name)
    signal packageRemoved(string name)
    signal packageFailed(string name, int exitCode)
    signal installedRefreshed()
    signal requestOpen(string query)
    signal requestToggle()

    function _startAction(action, pkgName) {
        if (!pkgName || pkgName.trim().length === 0) return false;
        var name = pkgName.trim();
        if (installProc.running) {
            cancelInstall();
        }
        root.activeAction = action;
        root.activePackage = name;
        root.isBusy = true;
        root.installSuccess = false;
        root.installFailed = false;
        root.status = "running";
        root.activeExitCode = 0;
        lModel.clear();
        lModel.append({
            text: action === "remove"
                ? ("==> Initiating removal of: " + name)
                : ("==> Initiating installation of: " + name)
        });

        installProc.command = ["mirai-pkg", action, name];
        installProc.running = true;
        return true;
    }

    function installPackage(pkgName) {
        return root._startAction("install", pkgName);
    }

    function removePackage(pkgName) {
        return root._startAction("remove", pkgName);
    }

    function cancelInstall() {
        Quickshell.execDetached(["mirai-pkg", "cancel"]);

        if (installProc.running) {
            installProc.running = false;
        }
        lModel.append({ text: "==> Operation cancelled by user." });
        root.isBusy = false;
        root.installSuccess = false;
        root.installFailed = true;
        root.status = "failed";
        root.activeExitCode = 130;
    }

    function clearLogs() {
        lModel.clear();
    }

    function dismiss() {
        if (root.isBusy) {
            cancelInstall();
        }
        root.installSuccess = false;
        root.installFailed = false;
        root.status = "idle";
        root.activeAction = "";
        root.activePackage = "";
        root.activeExitCode = 0;
        lModel.clear();
    }

    // =========================================================================
    // Single Installed Packages Watcher & Map
    // =========================================================================
    property var installedMap: ({})
    property var installedList: []
    readonly property int installedCount: installedList ? installedList.length : 0
    property string pkgStampPath: "/tmp/mirai-pkg-stamp"
    property bool isRefreshingInstalled: false

    property FileView stampWatcher: FileView {
        path: root.pkgStampPath
        watchChanges: true
        preload: false
        printErrors: false
        onFileChanged: reloadDebounce.restart()
    }

    property Timer reloadDebounce: Timer {
        id: reloadDebounce
        interval: 800
        repeat: false
        onTriggered: root.refreshInstalledPackages()
    }

    property Process _installedProc: Process {
        id: installedProc
        command: ["pacman", "-Qq"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                var lines = text.split("\n");
                var map = {};
                var list = [];
                for (var i = 0; i < lines.length; i++) {
                    var pkg = lines[i].trim();
                    if (pkg.length > 0 && !map[pkg]) {
                        map[pkg] = true;
                        list.push(pkg);
                    }
                }
                list.sort();
                root.installedMap = map;
                root.installedList = list;
                root.installedRefreshed();
            }
        }
        onExited: {
            root.isRefreshingInstalled = false;
        }
    }

    function refreshInstalledPackages() {
        if (!root.isRefreshingInstalled && !installedProc.running) {
            root.isRefreshingInstalled = true;
            installedProc.running = true;
        }
    }

    function isInstalled(pkgName) {
        return Boolean(root.installedMap && root.installedMap[pkgName]);
    }

    // =========================================================================
    // IPC Target
    // =========================================================================
    IpcHandler {
        target: "pkgservice"

        function toggle(): string {
            root.requestToggle();
            return "ok";
        }

        function open(query: string): string {
            root.requestOpen(query || "");
            return "ok";
        }

        function install(pkg: string): string {
            return root.installPackage(pkg) ? "started" : "error";
        }

        function remove(pkg: string): string {
            return root.removePackage(pkg) ? "started" : "error";
        }

        function cancel(): string {
            root.cancelInstall();
            return "cancelled";
        }

        function isInstalled(pkg: string): bool {
            return root.isInstalled(pkg);
        }

        function ping(): string {
            return "pong";
        }
    }

    Component.onCompleted: {
        // Ensure stamp exists
        Quickshell.execDetached(["touch", root.pkgStampPath]);
        refreshInstalledPackages();
    }
}
