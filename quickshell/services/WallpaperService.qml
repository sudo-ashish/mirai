pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root

    property var wallpapers: []
    property string activeWallpaper: ConfigService.appearance.wallpaper || ""
    property bool isSwitching: false
    property string switchingTo: ""
    property bool isOpen: false

    readonly property string listScriptPath: "mirai-wallpaper"
    readonly property int middleIndex: root.wallpapers && root.wallpapers.length > 0 ? Math.floor(root.wallpapers.length / 2) : 0

    function refresh() {
        if (!listProc.running) {
            listProc.running = true;
        }
    }

    property Process switchProc: Process {
        id: switchProc
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                root.isSwitching = false;
                root.switchingTo = "";
                root.refresh();
            }
        }
        onExited: function(exitCode, exitStatus) {
            root.isSwitching = false;
            root.switchingTo = "";
            root.refresh();
        }
    }

    function switchWallpaper(wallpaperPath) {
        if (!wallpaperPath) return false;
        var p = String(wallpaperPath).trim();
        root.isSwitching = true;
        root.switchingTo = p;
        root.activeWallpaper = p;
        ConfigService.setWallpaper(p);

        switchProc.command = [root.listScriptPath, "switch", p];
        switchProc.running = true;
        switchResetTimer.restart();
        return true;
    }

    function setWallpaper(filePath) {
        return switchWallpaper(filePath);
    }

    function centerActiveWallpaper(list) {
        if (!list || list.length <= 1) return list || [];
        var activeIdx = -1;
        for (var i = 0; i < list.length; i++) {
            if (list[i].isActive) {
                activeIdx = i;
                break;
            }
        }
        if (activeIdx === -1) return list;

        var n = list.length;
        var targetMid = Math.floor(n / 2);
        var shift = (activeIdx - targetMid + n) % n;
        if (shift === 0) return list;

        var rotated = [];
        for (var j = 0; j < n; j++) {
            rotated.push(list[(j + shift) % n]);
        }
        return rotated;
    }

    property Timer switchResetTimer: Timer {
        interval: 1500
        repeat: false
        onTriggered: {
            root.isSwitching = false;
            root.switchingTo = "";
            root.refresh();
        }
    }

    property Process listProc: Process {
        id: listProc
        command: [root.listScriptPath, "list"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                var raw = text.trim();
                if (!raw) return;
                try {
                    var parsed = JSON.parse(raw);
                    if (Array.isArray(parsed)) {
                        for (var i = 0; i < parsed.length; i++) {
                            if (parsed[i].isActive) {
                                root.activeWallpaper = parsed[i].path;
                                break;
                            }
                        }
                        root.wallpapers = root.centerActiveWallpaper(parsed);
                    }
                } catch (e) {
                    console.warn("[WallpaperService] Failed to parse wallpapers JSON:", e);
                }
            }
        }
    }

    function next() {
        if (!root.wallpapers || root.wallpapers.length <= 1) return;
        var idx = -1;
        for (var i = 0; i < root.wallpapers.length; i++) {
            if (root.wallpapers[i].path === root.activeWallpaper || root.wallpapers[i].isActive) {
                idx = i;
                break;
            }
        }
        var nextIdx = (idx + 1) % root.wallpapers.length;
        switchWallpaper(root.wallpapers[nextIdx].path);
    }

    function prev() {
        if (!root.wallpapers || root.wallpapers.length <= 1) return;
        var idx = -1;
        for (var i = 0; i < root.wallpapers.length; i++) {
            if (root.wallpapers[i].path === root.activeWallpaper || root.wallpapers[i].isActive) {
                idx = i;
                break;
            }
        }
        var prevIdx = (idx - 1 + root.wallpapers.length) % root.wallpapers.length;
        switchWallpaper(root.wallpapers[prevIdx].path);
    }

    function onThemeChanged(themeId) {
        root.refresh();
    }

    // React to ThemeService changes
    Connections {
        target: ThemeService
        function onCurrentThemeIdChanged() {
            root.refresh();
        }
    }

    // =========================================================================
    // IPC Target
    // =========================================================================
    IpcHandler {
        target: "wallpaper"

        function get(): string {
            return root.activeWallpaper;
        }

        function list(): string {
            return JSON.stringify(root.wallpapers);
        }

        function set(path: string): string {
            return root.switchWallpaper(path) ? "ok" : "error";
        }

        function next(): string {
            root.next();
            return root.activeWallpaper;
        }

        function prev(): string {
            root.prev();
            return root.activeWallpaper;
        }

        function sync(path: string): string {
            if (path && path.length > 0) {
                root.activeWallpaper = path;
                ConfigService.setWallpaper(path);
                root.refresh();
            }
            return "ok";
        }

        function ping(): string {
            return "pong";
        }
    }

    Component.onCompleted: {
        root.refresh();
    }
}
