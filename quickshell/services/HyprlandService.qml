pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

Scope {
    id: root

    // =========================================================================
    // Core Hyprland Workspaces & Monitors
    // =========================================================================
    readonly property var focusedWorkspace: Hyprland.focusedWorkspace
    readonly property var focusedMonitor: Hyprland.focusedMonitor
    readonly property var workspacesModel: Hyprland.workspaces
    property var mruWorkspaceIds: []

    function _recordFocusedWorkspace(ws) {
        if (!ws || ws.id <= 0) return;
        var next = [ws.id];
        var existingIds = {};
        if (Hyprland.workspaces && Hyprland.workspaces.values) {
            var wsList = Hyprland.workspaces.values;
            for (var i = 0; i < wsList.length; i++) {
                if (wsList[i] && wsList[i].id > 0) {
                    existingIds[wsList[i].id] = true;
                }
            }
        }
        for (var j = 0; j < root.mruWorkspaceIds.length; j++) {
            var wid = root.mruWorkspaceIds[j];
            if (wid !== ws.id && (Object.keys(existingIds).length === 0 || existingIds[wid])) {
                next.push(wid);
            }
        }
        root.mruWorkspaceIds = next;
    }

    property Timer _toplevelRefreshTimer: Timer {
        interval: 40
        repeat: false
        onTriggered: {
            Hyprland.refreshMonitors();
            Hyprland.refreshToplevels();
            Hyprland.refreshWorkspaces();
        }
    }

    Connections {
        target: Hyprland
        function onFocusedWorkspaceChanged() {
            root._recordFocusedWorkspace(Hyprland.focusedWorkspace);
        }
        function onRawEvent(event) {
            if (!event || !event.name) return;
            var n = event.name;
            if (["monitoradded", "monitoraddedv2", "monitorremoved", "configreloaded"].includes(n)) {
                root._restoreTimer.restart();
                if (n === "configreloaded") root._restoreTouchpad();
            }
            if (n === "openwindow" || n === "closewindow" || n === "movewindow" || n === "movewindowv2" ||
                n === "fullscreen" || n === "changefloatingmode" || n === "activewindow" || n === "activewindowv2" ||
                n === "workspace" || n === "workspacev2" || n === "focusedmon" || n === "focusedmonv2" ||
                n === "monitoradded" || n === "monitorremoved" || n === "configreloaded") {
                root._toplevelRefreshTimer.restart();
            }
        }
    }

    // Active regular workspaces (id > 0) that currently have at least one mapped window, sorted in MRU order
    function activeWorkspacesWithApps() {
        var res = [];
        if (!Hyprland.workspaces || !Hyprland.workspaces.values) return res;

        var wsList = Hyprland.workspaces.values;
        var tlList = (Hyprland.toplevels && Hyprland.toplevels.values) ? Hyprland.toplevels.values : [];

        var windowsByWs = {};
        var seenByWs = {};
        function addToWs(wid, tl) {
            if (!tl || wid <= 0) return;
            var ipc = tl.lastIpcObject || {};
            if (ipc.mapped === false) return;
            var sz = ipc.size;
            if (sz && sz.length >= 2 && (sz[0] <= 0 || sz[1] <= 0)) return;
            var key = tl.address || String(tl);
            if (!windowsByWs[wid]) {
                windowsByWs[wid] = [];
                seenByWs[wid] = {};
            }
            if (!seenByWs[wid][key]) {
                seenByWs[wid][key] = true;
                windowsByWs[wid].push(tl);
            }
        }

        for (var i = 0; i < tlList.length; i++) {
            var tl = tlList[i];
            if (tl && tl.workspace && tl.workspace.id > 0) {
                addToWs(tl.workspace.id, tl);
            }
        }

        var screenByName = {};
        if (Quickshell.screens) {
            for (var s = 0; s < Quickshell.screens.length; s++) {
                var scr = Quickshell.screens[s];
                if (scr && scr.name) screenByName[scr.name] = scr;
            }
        }

        for (var j = 0; j < wsList.length; j++) {
            var ws = wsList[j];
            if (!ws || ws.id <= 0) continue;
            if (ws.toplevels && ws.toplevels.values) {
                for (var k = 0; k < ws.toplevels.values.length; k++) {
                    addToWs(ws.id, ws.toplevels.values[k]);
                }
            }
            var wlist = windowsByWs[ws.id];
            if (!wlist || wlist.length === 0) continue;

            var mon = ws.monitor;
            var monName = mon ? mon.name : "";
            var scrMatch = monName ? screenByName[monName] : null;
            var monX = mon ? (mon.x || 0) : 0;
            var monY = mon ? (mon.y || 0) : 0;
            var monScale = (mon && mon.scale && mon.scale > 0) ? mon.scale : 1.0;
            var monW = (scrMatch && scrMatch.width > 0)
                ? scrMatch.width
                : Math.round(((mon && mon.width > 0) ? mon.width : 1920) / monScale);
            var monH = (scrMatch && scrMatch.height > 0)
                ? scrMatch.height
                : Math.round(((mon && mon.height > 0) ? mon.height : 1080) / monScale);
            if (monW <= 0) monW = 1920;
            if (monH <= 0) monH = 1080;

            // Usable workspace bounds excluding reserved panel/bar zones
            var monIpc = (mon && mon.lastIpcObject) ? mon.lastIpcObject : ({});
            var resArr = (monIpc.reserved && monIpc.reserved.length >= 4) ? monIpc.reserved : [0, 0, 0, 0];
            var resL = Number(resArr[0]) || 0;
            var resT = Number(resArr[1]) || 0;
            var resR = Number(resArr[2]) || 0;
            var resB = Number(resArr[3]) || 0;
            var workX = monX + resL;
            var workY = monY + resT;
            var workW = Math.max(1, monW - resL - resR);
            var workH = Math.max(1, monH - resT - resB);

            var visibleWins = [];
            for (var v = 0; v < wlist.length; v++) {
                var vipc = wlist[v].lastIpcObject || {};
                if (vipc.hidden !== true) visibleWins.push(wlist[v]);
            }
            if (visibleWins.length === 0) visibleWins = wlist;

            visibleWins.sort(function(a, b) {
                var ia = a.lastIpcObject || {};
                var ib = b.lastIpcObject || {};
                var fa = ia.fullscreen ? 2 : (ia.floating ? 1 : 0);
                var fb = ib.fullscreen ? 2 : (ib.floating ? 1 : 0);
                if (fa !== fb) return fa - fb;
                var ha = (typeof ia.focusHistoryID === "number") ? ia.focusHistoryID : 9999;
                var hb = (typeof ib.focusHistoryID === "number") ? ib.focusHistoryID : 9999;
                return hb - ha;
            });

            var minHist = 999999;
            var winEntries = [];
            for (var w = 0; w < visibleWins.length; w++) {
                var t = visibleWins[w];
                var tipc = t.lastIpcObject || {};
                var hist = (typeof tipc.focusHistoryID === "number") ? tipc.focusHistoryID : 999999;
                if (hist < minHist) minHist = hist;
                var atArr = (tipc.at && tipc.at.length >= 2) ? tipc.at : [monX, monY];
                var szArr = (tipc.size && tipc.size.length >= 2) ? tipc.size : [monW, monH];
                winEntries.push({
                    address: t.address || "",
                    toplevel: t,
                    appClass: tipc["class"] || tipc.initialClass || "",
                    x: atArr[0] || 0,
                    y: atArr[1] || 0,
                    w: Math.max(1, szArr[0] || monW),
                    h: Math.max(1, szArr[1] || monH),
                    floating: Boolean(tipc.floating),
                    fullscreen: Boolean(tipc.fullscreen),
                    focused: Boolean(t.activated || hist === 0)
                });
            }

            for (var h = 0; h < wlist.length; h++) {
                var hipc = wlist[h].lastIpcObject || {};
                var hval = (typeof hipc.focusHistoryID === "number") ? hipc.focusHistoryID : 999999;
                if (hval < minHist) minHist = hval;
            }

            var mruIdx = root.mruWorkspaceIds.indexOf(ws.id);
            res.push({
                id: ws.id,
                name: ws.name || String(ws.id),
                monitorName: monName,
                monX: workX,
                monY: workY,
                monW: workW,
                monH: workH,
                fullMonW: monW,
                fullMonH: monH,
                windows: winEntries,
                _mruIdx: mruIdx >= 0 ? mruIdx : 999999,
                _minHist: minHist
            });
        }

        var focId = (Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.id > 0) ? Hyprland.focusedWorkspace.id : -1;
        res.sort(function(a, b) {
            if (a.id === focId && b.id !== focId) return -1;
            if (b.id === focId && a.id !== focId) return 1;
            if (a._mruIdx !== b._mruIdx) return a._mruIdx - b._mruIdx;
            if (a._minHist !== b._minHist) return a._minHist - b._minHist;
            return a.id - b.id;
        });

        return res;
    }

    function exitSubmap() {
        if (Hyprland.usingLua) {
            Hyprland.dispatch("hl.dsp.submap('reset')");
        } else {
            Hyprland.dispatch("submap reset");
        }
    }

    // Per-monitor workspace helper to eliminate global mirroring
    function workspacesForMonitor(monitorName) {
        var res = [];
        if (!Hyprland.workspaces || !Hyprland.workspaces.values) return res;
        var list = Hyprland.workspaces.values;
        for (var i = 0; i < list.length; i++) {
            var ws = list[i];
            if (ws && ws.monitor && ws.monitor.name === monitorName) {
                res.push(ws);
            }
        }
        res.sort(function(a, b) { return a.id - b.id; });
        return res;
    }

    function activeWorkspaceIdForMonitor(monitorName) {
        if (!Hyprland.monitors || !Hyprland.monitors.values) return 1;
        var list = Hyprland.monitors.values;
        for (var i = 0; i < list.length; i++) {
            var m = list[i];
            if (m && m.name === monitorName && m.activeWorkspace) {
                return m.activeWorkspace.id;
            }
        }
        return 1;
    }

    function switchToWorkspace(id) {
        if (!id) return;
        if (Hyprland.usingLua) {
            Hyprland.dispatch("hl.dsp.focus({ workspace = \"" + id + "\" })");
        } else {
            Hyprland.dispatch("workspace " + id);
        }
    }

    function nextWorkspace() {
        if (Hyprland.usingLua) {
            Hyprland.dispatch("hl.dsp.focus({ workspace = \"+1\" })");
        } else {
            Hyprland.dispatch("workspace e+1");
        }
    }

    function prevWorkspace() {
        if (Hyprland.usingLua) {
            Hyprland.dispatch("hl.dsp.focus({ workspace = \"-1\" })");
        } else {
            Hyprland.dispatch("workspace e-1");
        }
    }

    // =========================================================================
    // Display, Refresh Rate & Scaling Controls
    // =========================================================================
    property var displays: []
    property string selectedMonitorName: ""
    property real currentRefreshRate: 0
    property real maxRefreshRate: 0
    property var supportedRates: []
    property string displayError: ""
    property var _displayQueue: []
    property var _currentRequest: null
    property int _startupRetries: 3
    signal refreshRateChanged(real hz, string mode, string monitorName)

    property Timer _restoreTimer: Timer {
        interval: 450
        onTriggered: root._queueDisplay(["restore"])
    }

    function _queueDisplay(request) {
        const queue = root._displayQueue.filter(r => r[0] !== request[0] || r[1] !== request[1]);
        queue.push(request);
        root._displayQueue = queue;
        root._runNextDisplay();
    }

    function _runNextDisplay() {
        if (root._currentRequest || !root._displayQueue.length) return;
        root._currentRequest = root._displayQueue[0];
        root._displayQueue = root._displayQueue.slice(1);
        displayProc.command = ["mirai-display"].concat(root._currentRequest);
        displayProc.running = true;
    }

    property Process _displayProc: Process {
        id: displayProc
        stdout: SplitParser {
            onRead: line => {
                try {
                    const monitors = JSON.parse(line);
                    root.displays = monitors;
                    const selected = monitors.find(m => m.name === root.selectedMonitorName)
                        || monitors.find(m => m.focused) || monitors[0];
                    root.selectDisplay(selected ? selected.name : "");
                    if (!selected && root._startupRetries-- > 0) root._restoreTimer.restart();
                } catch (error) {
                    console.warn("Invalid display report", error);
                }
            }
        }
        onExited: (code, status) => {
            const request = root._currentRequest;
            root._currentRequest = null;
            if (code !== 0 || status !== 0) {
                root.displayError = "Could not apply or read display settings. Check mirai logs shell.";
                if (request[0] === "restore" && root._startupRetries-- > 0)
                    root._restoreTimer.restart();
            } else if (request[0] !== "list") {
                root.displayError = "";
                if (request[0] === "rate") {
                    const hz = Number(request[2]);
                    root.refreshRateChanged(hz, hz + "Hz", request[1]);
                }
            }
            if (request[0] !== "list") root.refreshMonitorsInfo();
            else root._runNextDisplay();
        }
    }

    function refreshMonitorsInfo() {
        root._queueDisplay(["list"]);
    }

    function selectDisplay(name) {
        const monitor = root.displays.find(m => m.name === name);
        root.selectedMonitorName = monitor ? monitor.name : "";
        root.supportedRates = monitor ? monitor.rates : [];
        root.maxRefreshRate = root.supportedRates[root.supportedRates.length - 1] || 0;
        root.currentRefreshRate = monitor ? root.supportedRates.reduce(
            (best, rate) => Math.abs(rate - monitor.refreshRate) < Math.abs(best - monitor.refreshRate)
                ? rate : best, root.supportedRates[0]) : 0;
    }

    function setScale(scaleVal) {
        const scale = Number(scaleVal);
        if (!root.selectedMonitorName || !isFinite(scale) || scale < 0.5 || scale > 4) return false;
        root._queueDisplay(["scale", root.selectedMonitorName, String(scale)]);
        return true;
    }

    function setRefreshRate(targetHz) {
        const hz = Number(targetHz);
        if (!root.selectedMonitorName || !isFinite(hz) || hz <= 0) return false;
        root._queueDisplay(["rate", root.selectedMonitorName, String(hz)]);
        return true;
    }

    function toggleRefreshRate() {
        const rates = root.supportedRates;
        if (!rates.length) return 0;
        const low = rates.find(rate => Math.round(rate) === 60 && rate < root.maxRefreshRate) || rates[0];
        const next = root.currentRefreshRate === root.maxRefreshRate ? low : root.maxRefreshRate;
        return root.setRefreshRate(next) ? Math.round(next) : 0;
    }

    function _escapeLuaString(val) {
        return String(val || "").replace(/\\/g, "\\\\").replace(/'/g, "\\'");
    }

    // =========================================================================
    // Touchpad Device Toggle & State
    // =========================================================================
    property bool touchpadEnabled: true
    property string touchpadDeviceName: ""

    signal touchpadChanged(bool enabled)

    property Process _touchpadQuery: Process {
        id: tpQuery
        command: [
            "sh", "-c",
            "hyprctl devices -j 2>/dev/null | jq -r '.mice[]? | select(.name | test(\"touchpad|trackpad\"; \"i\")) | .name' | head -n1"
        ]
        stdout: SplitParser {
            onRead: line => {
                var d = line.trim();
                if (d.length > 0) {
                    root.touchpadDeviceName = d;
                    root._restoreTouchpad();
                }
            }
        }
    }

    Connections {
        target: ConfigService
        function onReadyChanged() { root._restoreTouchpad(); }
    }

    function _restoreTouchpad() {
        if (!ConfigService.ready || !root.touchpadDeviceName) return;
        const saved = ConfigService.session;
        if (saved.touchpadName === root.touchpadDeviceName)
            root.setTouchpad(saved.touchpadEnabled, true);
    }

    property Process _touchpadApply: Process {
        property bool previous
        property bool desired
        property bool restoring
        onExited: (code, status) => {
            if (code !== 0 || status !== 0) {
                root.touchpadEnabled = previous;
                console.warn("Touchpad change failed");
            } else if (!restoring) {
                ConfigService.session.touchpadName = root.touchpadDeviceName;
                ConfigService.session.touchpadEnabled = desired;
                ConfigService.save();
                root.touchpadChanged(desired);
            }
        }
    }

    function setTouchpad(enabled, restoring) {
        var en = Boolean(enabled);
        var dev = root.touchpadDeviceName;
        if (!dev || root._touchpadApply.running) return false;

        var cmd = "hl.device({ name = '" + _escapeLuaString(dev) + "', enabled = " + (en ? "true" : "false") + " })";
        root._touchpadApply.previous = root.touchpadEnabled;
        root._touchpadApply.desired = en;
        root._touchpadApply.restoring = Boolean(restoring);
        root._touchpadApply.command = ["hyprctl", "eval", cmd];
        root._touchpadApply.running = true;
        root.touchpadEnabled = en;

        return true;
    }

    function toggleTouchpad() {
        setTouchpad(!root.touchpadEnabled);
    }

    // =========================================================================
    // IPC Target
    // =========================================================================
    IpcHandler {
        target: "hyprland"

        function setScale(scale: real): string {
            return root.setScale(scale) ? "ok" : "error";
        }

        function setRefreshRate(hz: int): string {
            return root.setRefreshRate(hz) ? "ok" : "error";
        }

        function toggleRefreshRate(): int {
            return root.toggleRefreshRate();
        }

        function touchpadStatus(): bool { return root.touchpadEnabled; }

        function toggleTouchpad(): bool {
            root.toggleTouchpad();
            return root.touchpadEnabled;
        }

        function setTouchpad(val: bool): string {
            return root.setTouchpad(val) ? "ok" : "error";
        }

        function ping(): string {
            return "pong";
        }
    }

    Component.onCompleted: {
        root._queueDisplay(["restore"]);
        tpQuery.running = true;
        // Pre-warm Hyprland workspace/toplevel IPC models and seed MRU
        var _w = Hyprland.workspaces;
        var _t = Hyprland.toplevels;
        root._recordFocusedWorkspace(Hyprland.focusedWorkspace);
    }
}
