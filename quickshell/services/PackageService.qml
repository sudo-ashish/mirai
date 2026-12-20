pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root

    // =========================================================================
    // Installation State
    // =========================================================================
    property bool isInstalling: false
    property bool installSuccess: false
    property bool installFailed: false
    property string activePackage: ""
    property int activeExitCode: 0
    property string status: "idle" // "idle", "installing", "success", "failed"

    readonly property bool showPill: isInstalling || installSuccess || installFailed
    property bool isPopupOpen: false

    property ListModel logModel: ListModel { id: lModel }

    property Timer autoDismissTimer: Timer {
        interval: 14000
        repeat: false
        onTriggered: {
            if (root.installSuccess && !root.isInstalling && !root.isPopupOpen) {
                root.dismiss();
            }
        }
    }

    onIsPopupOpenChanged: {
        if (!root.isPopupOpen && root.installSuccess && !root.isInstalling) {
            autoDismissTimer.restart();
        }
    }

    // Process to run yay install via mirai-pkg
    property Process _installProc: Process {
        id: installProc
        running: false

        stdout: SplitParser {
            onRead: line => {
                if (line && line.length > 0) {
                    if (lModel.count >= 600) {
                        lModel.remove(0, 50);
                    }
                    lModel.append({ text: line });
                }
            }
        }

        stderr: SplitParser {
            onRead: line => {
                if (line && line.length > 0) {
                    if (lModel.count >= 600) {
                        lModel.remove(0, 50);
                    }
                    lModel.append({ text: line });
                }
            }
        }

        onExited: (exitCode) => {
            root.isInstalling = false;
            root.activeExitCode = exitCode;
            if (exitCode === 0) {
                root.installSuccess = true;
                root.installFailed = false;
                root.status = "success";
                if (root.installedMap && root.activePackage) {
                    root.installedMap[root.activePackage] = true;
                }
                root.packageInstalled(root.activePackage);
                root.refreshInstalledPackages();
                if (!root.isPopupOpen) {
                    autoDismissTimer.restart();
                }
            } else {
                root.installSuccess = false;
                root.installFailed = true;
                root.status = "failed";
                root.packageFailed(root.activePackage, exitCode);
            }
        }
    }

    signal packageInstalled(string name)
    signal packageFailed(string name, int exitCode)
    signal installedRefreshed()
    signal requestToggle()

    function installPackage(pkgName) {
        if (!pkgName || pkgName.trim().length === 0) return false;
        var name = pkgName.trim();
        autoDismissTimer.stop();
        if (installProc.running) {
            cancelInstall();
        }
        root.activePackage = name;
        root.isInstalling = true;
        root.installSuccess = false;
        root.installFailed = false;
        root.status = "installing";
        root.activeExitCode = 0;
        lModel.clear();
        lModel.append({ text: "==> Initiating installation of: " + name });

        installProc.command = ["mirai-pkg", "install", name];
        installProc.running = true;
        return true;
    }

    function cancelInstall() {
        Quickshell.execDetached(["mirai-pkg", "cancel"]);

        if (installProc.running) {
            installProc.running = false;
        }
        lModel.append({ text: "==> Installation cancelled by user." });
        root.isInstalling = false;
        root.installSuccess = false;
        root.installFailed = true;
        root.status = "failed";
        root.activeExitCode = 130;
    }

    function dismiss() {
        autoDismissTimer.stop();
        if (root.isInstalling) {
            cancelInstall();
        }
        root.installSuccess = false;
        root.installFailed = false;
        root.status = "idle";
        root.activePackage = "";
        root.activeExitCode = 0;
    }

    // =========================================================================
    // Single Installed Packages Watcher & Map
    // =========================================================================
    property var installedMap: ({})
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
        stdout: SplitParser {
            splitMarker: ""
            onRead: text => {
                var lines = text.split("\n");
                var map = {};
                for (var i = 0; i < lines.length; i++) {
                    var pkg = lines[i].trim();
                    if (pkg.length > 0) map[pkg] = true;
                }
                root.installedMap = map;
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

        function install(pkg: string): string {
            return root.installPackage(pkg) ? "started" : "error";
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
