pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth

Scope {
    id: root

    // =========================================================================
    // Native Quickshell.Bluetooth Adapter State
    // =========================================================================
    readonly property BluetoothAdapter defaultAdapter: Bluetooth.defaultAdapter

    readonly property bool available: defaultAdapter !== null
    readonly property int adapterState: defaultAdapter ? defaultAdapter.state : BluetoothAdapterState.Disabled
    readonly property bool blocked: adapterState === BluetoothAdapterState.Blocked
    readonly property bool enabled: defaultAdapter ? defaultAdapter.enabled : false
    readonly property bool bluetoothEnabled: enabled
    readonly property bool discovering: defaultAdapter ? defaultAdapter.discovering : false
    property bool menuOpen: false

    // Auto-Connect & Trust State (Persisted via ConfigService)
    readonly property bool autoConnect: ConfigService.bluetooth.autoConnect
    readonly property string lastDeviceAddress: String(ConfigService.bluetooth.lastDeviceAddress || "").trim().toUpperCase()
    readonly property string lastDeviceName: String(ConfigService.bluetooth.lastDeviceName || "").trim()

    // Agent & Action Feedback State
    property bool agentReady: false
    property string connectingAddress: ""
    property string pairingAddress: ""
    property string actionErrorAddress: ""
    property string actionErrorMessage: ""
    readonly property bool busy: connectingAddress !== "" || pairingAddress !== ""

    // =========================================================================
    // Reactive Device Lists
    // =========================================================================
    function deviceDisplayName(dev) {
        if (!dev) return "Bluetooth Device";
        return dev.name || dev.deviceName || dev.address || "Bluetooth Device";
    }

    function batteryPercent(dev) {
        if (!dev || !dev.batteryAvailable) return -1;
        var val = Number(dev.battery);
        if (isNaN(val) || val < 0) return -1;
        return Math.round(val <= 1.0 ? val * 100 : val);
    }

    function _hasDisplayableName(dev) {
        if (!dev) return false;
        var dn = String(dev.deviceName || "").trim();
        if (dn.length > 0) return true;
        var n = String(dev.name || "").trim();
        if (n.length === 0) return false;
        if (/^([0-9A-Fa-f]{2}[:-]){5}[0-9A-Fa-f]{2}$/.test(n)) return false;
        return true;
    }

    readonly property var connectedDevices: {
        var list = [];
        if (!defaultAdapter || !defaultAdapter.devices || !defaultAdapter.devices.values) return list;
        var devs = defaultAdapter.devices.values;
        for (var i = 0; i < devs.length; i++) {
            var d = devs[i];
            if (d && d.connected) {
                list.push(d);
            }
        }
        return list;
    }

    readonly property var pairedDevices: {
        var list = [];
        if (!defaultAdapter || !defaultAdapter.devices || !defaultAdapter.devices.values) return list;
        var devs = defaultAdapter.devices.values;
        var lastAddr = root.lastDeviceAddress;
        for (var i = 0; i < devs.length; i++) {
            var d = devs[i];
            if (d && (d.paired || d.bonded) && !d.connected) {
                if (lastAddr && String(d.address || "").toUpperCase() === lastAddr) {
                    list.unshift(d);
                } else {
                    list.push(d);
                }
            }
        }
        return list;
    }

    readonly property var availableDevices: {
        var list = [];
        if (!defaultAdapter || !defaultAdapter.devices || !defaultAdapter.devices.values) return list;
        var devs = defaultAdapter.devices.values;
        for (var i = 0; i < devs.length; i++) {
            var d = devs[i];
            if (d && !d.paired && !d.bonded && !d.connected && root._hasDisplayableName(d)) {
                list.push(d);
            }
        }
        return list;
    }

    readonly property string iconKey: {
        if (!enabled) return "bluetoothOff";
        if (connectedDevices.length > 0) return "bluetoothConnected";
        return "bluetooth";
    }

    // =========================================================================
    // Signals for OSD & Event Coordination
    // =========================================================================
    signal deviceConnected(string name)
    signal deviceDisconnected(string name)
    signal passkeyDisplay(string address, string code)

    // =========================================================================
    // Connection Snapshot Tracking, Trusting & Auto-Connect Orchestration
    // =========================================================================
    property var _connectedCache: ({})
    property bool _startupSettled: false
    property bool _autoConnectDoneForCycle: false
    property int _autoConnectRetries: 0
    property string _userDisconnectedAddr: ""

    property int _scanRetainers: 0
    property bool _pendingScan: false

    property Timer _startupTimer: Timer {
        interval: 600
        repeat: false
        onTriggered: {
            root._syncConnectedSnapshot(false);
            root._startupSettled = true;
            root._scheduleAutoConnect(800);
        }
    }

    property Timer _autoConnectTimer: Timer {
        interval: 1200
        repeat: false
        onTriggered: root._attemptAutoConnect()
    }

    property Timer _scanTimeoutTimer: Timer {
        interval: 25000
        repeat: false
        onTriggered: root.stopScan()
    }

    property Timer _errorClearTimer: Timer {
        interval: 4500
        repeat: false
        onTriggered: {
            root.actionErrorAddress = "";
            root.actionErrorMessage = "";
        }
    }

    function _syncConnectedSnapshot(emitSignals) {
        var current = {};
        var list = root.connectedDevices;
        for (var i = 0; i < list.length; i++) {
            var dev = list[i];
            var addr = String(dev.address || "").toUpperCase();
            if (!addr) continue;
            var dname = root.deviceDisplayName(dev);
            current[addr] = dname;

            if (!root._connectedCache[addr]) {
                // Trust and persist every connected device as the last connected device
                if (!dev.trusted) {
                    dev.trusted = true;
                }
                ConfigService.setLastBluetoothDevice(addr, dname);
                if (root._userDisconnectedAddr === addr) {
                    root._userDisconnectedAddr = "";
                }
                if (emitSignals) {
                    root.deviceConnected(dname);
                }
            }
        }

        if (emitSignals) {
            for (var oldAddr in root._connectedCache) {
                if (!current[oldAddr]) {
                    root.deviceDisconnected(root._connectedCache[oldAddr] || "Bluetooth Device");
                }
            }
        }
        root._connectedCache = current;
    }

    onConnectedDevicesChanged: {
        root._syncConnectedSnapshot(root._startupSettled);
    }

    onDefaultAdapterChanged: {
        if (root.defaultAdapter && !root._startupSettled) {
            root._syncConnectedSnapshot(false);
        }
        root._scheduleAutoConnect(1200);
    }

    onEnabledChanged: {
        if (root.enabled) {
            root._autoConnectDoneForCycle = false;
            root._autoConnectRetries = 0;
            root._userDisconnectedAddr = "";
            if (root._pendingScan || root._scanRetainers > 0) {
                root._pendingScan = false;
                root.startScan();
            }
            root._scheduleAutoConnect(1200);
        } else {
            root._autoConnectTimer.stop();
            root._scanTimeoutTimer.stop();
            root._autoConnectDoneForCycle = false;
            root._autoConnectRetries = 0;
            root._userDisconnectedAddr = "";
            root.connectingAddress = "";
            root.pairingAddress = "";
        }
    }

    Connections {
        target: ConfigService.bluetooth
        function onLastDeviceAddressChanged() {
            if (root.lastDeviceAddress !== "" && !root._autoConnectDoneForCycle) {
                root._scheduleAutoConnect(900);
            }
        }
        function onAutoConnectChanged() {
            if (root.autoConnect) {
                root._autoConnectDoneForCycle = false;
                root._autoConnectRetries = 0;
                root._userDisconnectedAddr = "";
                root._scheduleAutoConnect(400);
            } else {
                root._autoConnectTimer.stop();
            }
        }
    }

    function _scheduleAutoConnect(delayMs) {
        if (!root._startupSettled) return;
        if (!root.autoConnect || !root.lastDeviceAddress) return;
        if (!root.enabled || root.adapterState !== BluetoothAdapterState.Enabled) return;
        if (root._autoConnectDoneForCycle) return;
        _autoConnectTimer.interval = delayMs !== undefined ? delayMs : 1200;
        _autoConnectTimer.restart();
    }

    function _attemptAutoConnect() {
        if (!root.autoConnect) return;
        var targetAddr = root.lastDeviceAddress;
        if (!targetAddr) return;
        if (!root.enabled || !root.defaultAdapter || root.adapterState !== BluetoothAdapterState.Enabled) return;
        if (root._autoConnectDoneForCycle) return;
        if (root._userDisconnectedAddr === targetAddr) return;
        if (root.connectedDevices.length > 0) {
            root._autoConnectDoneForCycle = true;
            return;
        }
        if (root.busy || actionProc.running) {
            _autoConnectTimer.interval = 1200;
            _autoConnectTimer.restart();
            return;
        }

        var dev = root.findDevice(targetAddr);
        if (!dev) {
            if (root._autoConnectRetries < 4) {
                root._autoConnectRetries++;
                _autoConnectTimer.interval = 1200;
                _autoConnectTimer.restart();
            } else {
                root._autoConnectDoneForCycle = true;
            }
            return;
        }

        if (dev.connected) {
            if (!dev.trusted) dev.trusted = true;
            root._autoConnectDoneForCycle = true;
            return;
        }

        if (!(dev.paired || dev.bonded)) {
            root._autoConnectDoneForCycle = true;
            return;
        }

        // Ensure the last connected device is trusted in BlueZ and initiate auto-connect
        if (!dev.trusted) {
            dev.trusted = true;
        }
        root._autoConnectDoneForCycle = true;
        root._startAction("connect", targetAddr, true);
    }

    // =========================================================================
    // BlueZ Pairing & Service Authorization Agent (org.bluez.Agent1)
    // =========================================================================
    property Timer _agentRestartTimer: Timer {
        interval: 2500
        repeat: false
        onTriggered: {
            if (!agentProc.running) {
                agentProc.running = true;
            }
        }
    }

    property Process _agentProc: Process {
        id: agentProc
        command: ["mirai-bluetooth", "agent"]
        stdout: SplitParser {
            onRead: line => {
                var raw = String(line || "").trim();
                if (!raw) return;
                try {
                    var msg = JSON.parse(raw);
                    if (msg.event === "agent_ready") {
                        root.agentReady = true;
                    } else if (msg.event === "agent_offline" || msg.event === "agent_error") {
                        root.agentReady = false;
                    } else if (msg.event === "passkey" && msg.code) {
                        root.passkeyDisplay(msg.address || "", msg.code);
                    }
                } catch (e) {
                }
            }
        }
        onExited: (exitCode, exitStatus) => {
            root.agentReady = false;
            _agentRestartTimer.restart();
        }
    }

    // =========================================================================
    // Power & Discovery Controls
    // =========================================================================
    property Process _powerProc: Process {
        id: powerProc
        stdout: StdioCollector { waitForEnd: true }
        stderr: StdioCollector { waitForEnd: true }
        onExited: (exitCode, exitStatus) => {
            if (root.enabled && (root._pendingScan || root._scanRetainers > 0)) {
                root._pendingScan = false;
                root.startScan();
            }
        }
    }

    function setPower(on) {
        var next = Boolean(on);
        root.actionErrorAddress = "";
        root.actionErrorMessage = "";

        if (!next) {
            root.stopScan();
            root._pendingScan = false;
            root._autoConnectTimer.stop();
            root._autoConnectDoneForCycle = false;
            root._userDisconnectedAddr = "";
            if (defaultAdapter && defaultAdapter.state !== BluetoothAdapterState.Blocked) {
                defaultAdapter.enabled = false;
            } else if (!powerProc.running) {
                powerProc.command = ["mirai-bluetooth", "power", "off"];
                powerProc.running = true;
            }
        } else {
            root._autoConnectDoneForCycle = false;
            root._autoConnectRetries = 0;
            root._userDisconnectedAddr = "";
            if (root._scanRetainers > 0 || root.menuOpen) {
                root._pendingScan = true;
            }
            if (defaultAdapter && defaultAdapter.state !== BluetoothAdapterState.Blocked) {
                defaultAdapter.enabled = true;
                defaultAdapter.pairable = true;
            } else if (!powerProc.running) {
                powerProc.command = ["mirai-bluetooth", "power", "on"];
                powerProc.running = true;
            }
        }
        return next;
    }

    function togglePower() {
        return setPower(!root.enabled);
    }

    function retainScan() {
        root._scanRetainers++;
        if (root._scanRetainers === 1) {
            root.startScan();
        }
    }

    function releaseScan() {
        if (root._scanRetainers > 0) {
            root._scanRetainers--;
        }
        if (root._scanRetainers === 0) {
            root.stopScan();
        }
    }

    function startScan() {
        if (!defaultAdapter || !root.enabled) {
            if (root._scanRetainers > 0 || root.menuOpen) {
                root._pendingScan = true;
            }
            return;
        }
        if (root.busy || actionProc.running) {
            root._pendingScan = true;
            return;
        }
        root._pendingScan = false;
        defaultAdapter.pairable = true;
        defaultAdapter.discovering = true;
        _scanTimeoutTimer.restart();
    }

    function stopScan() {
        root._pendingScan = false;
        _scanTimeoutTimer.stop();
        if (defaultAdapter && defaultAdapter.discovering) {
            defaultAdapter.discovering = false;
        }
    }

    // =========================================================================
    // Device Lookup & Action Runner (Connect / Pair / Disconnect / Forget / Trust)
    // =========================================================================
    function findDevice(arg) {
        if (!arg) return null;
        if (typeof arg === "object") return arg;
        if (!defaultAdapter || !defaultAdapter.devices || !defaultAdapter.devices.values) return null;
        var needle = String(arg).trim();
        var needleUpper = needle.toUpperCase();
        var list = defaultAdapter.devices.values;
        for (var i = 0; i < list.length; i++) {
            var d = list[i];
            if (!d) continue;
            if (String(d.address || "").toUpperCase() === needleUpper || d.name === needle || d.deviceName === needle) {
                return d;
            }
        }
        return null;
    }

    function _resolveAddress(devOrAddr) {
        if (!devOrAddr) return "";
        if (typeof devOrAddr === "object") {
            return String(devOrAddr.address || "").trim().toUpperCase();
        }
        var found = findDevice(devOrAddr);
        if (found && found.address) {
            return String(found.address).trim().toUpperCase();
        }
        var raw = String(devOrAddr).trim().toUpperCase();
        if (/^([0-9A-F]{2}[:-]){5}[0-9A-F]{2}$/.test(raw)) {
            return raw.replace(/-/g, ":");
        }
        return "";
    }

    property int _actionSeq: 0
    property int _activeSeq: 0
    property string _activeKind: ""
    property string _activeAddr: ""
    property bool _activeSilent: false
    property bool _actionExited: false
    property bool _actionStdoutDone: false
    property int _actionExitCode: 0
    property string _actionStdoutText: ""
    property var _queuedAction: null

    property Timer _actionTimeoutTimer: Timer {
        interval: 35000
        repeat: false
        onTriggered: {
            if (actionProc.running) {
                var addr = root._activeAddr;
                var silent = root._activeSilent;
                root._actionSeq++;
                actionProc.running = false;
                root.connectingAddress = "";
                root.pairingAddress = "";
                if (!silent && addr) {
                    root.actionErrorAddress = addr;
                    root.actionErrorMessage = "Bluetooth request timed out";
                    _errorClearTimer.restart();
                }
            }
        }
    }

    property Process _actionProc: Process {
        id: actionProc
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                root._actionStdoutText = String(text || "").trim();
                root._actionStdoutDone = true;
                root._tryFinalizeAction();
            }
        }
        stderr: StdioCollector { waitForEnd: true }
        onExited: (exitCode, exitStatus) => {
            root._actionExitCode = exitCode;
            root._actionExited = true;
            root._tryFinalizeAction();
        }
    }

    function _tryFinalizeAction() {
        if (!root._actionExited || !root._actionStdoutDone) return;
        _actionTimeoutTimer.stop();

        var seq = root._activeSeq;
        var kind = root._activeKind;
        var addr = root._activeAddr;
        var silent = root._activeSilent;
        var exitCode = root._actionExitCode;
        var rawOut = root._actionStdoutText;

        root._activeKind = "";
        root._activeAddr = "";
        root._activeSilent = false;
        root.connectingAddress = "";
        root.pairingAddress = "";

        if (seq === root._actionSeq) {
            var parsed = null;
            if (rawOut) {
                var lines = rawOut.split("\n");
                for (var i = lines.length - 1; i >= 0; i--) {
                    var line = lines[i].trim();
                    if (!line) continue;
                    try {
                        parsed = JSON.parse(line);
                        break;
                    } catch (e) {
                    }
                }
            }

            var ok = (parsed && parsed.ok === true) || (parsed === null && exitCode === 0);
            if (ok) {
                root.actionErrorAddress = "";
                root.actionErrorMessage = "";
                if (kind === "connect" || kind === "pair") {
                    var dev = root.findDevice(addr);
                    var devName = (parsed && parsed.name) ? String(parsed.name) : root.deviceDisplayName(dev);
                    if (dev && !dev.trusted) {
                        dev.trusted = true;
                    }
                    ConfigService.setLastBluetoothDevice(addr, devName);
                } else if (kind === "forget") {
                    if (addr === root.lastDeviceAddress) {
                        ConfigService.clearLastBluetoothDevice();
                    }
                }
            } else if (!silent) {
                var errMsg = (parsed && parsed.error) ? String(parsed.error) : "Bluetooth operation failed";
                root.actionErrorAddress = addr;
                root.actionErrorMessage = errMsg;
                _errorClearTimer.restart();
            }
        }

        if (root._queuedAction) {
            var nextAct = root._queuedAction;
            root._queuedAction = null;
            Qt.callLater(function() {
                root._startAction(nextAct.kind, nextAct.addr, nextAct.silent);
            });
            return;
        }

        if (root._pendingScan && root._scanRetainers > 0 && root.enabled && root.connectedDevices.length === 0) {
            root._pendingScan = false;
            root.startScan();
        }
    }

    function _startAction(kind, addr, silent) {
        if (!addr) return false;

        if (actionProc.running) {
            if (root._activeSilent && !silent) {
                // User-initiated action supersedes background silent auto-connect
                root._queuedAction = { kind: kind, addr: addr, silent: false };
                root._actionSeq++;
                actionProc.running = false;
                return true;
            }
            if (root._activeAddr === addr && root._activeKind === kind) {
                return false;
            }
            if (!silent) {
                root._queuedAction = { kind: kind, addr: addr, silent: false };
            }
            return false;
        }

        // Stop active discovery before pairing or connecting so BlueZ HCI doesn't collide
        if (kind === "connect" || kind === "pair") {
            if (root._scanRetainers > 0 && root.discovering) {
                root._pendingScan = true;
            }
            if (defaultAdapter && defaultAdapter.discovering) {
                defaultAdapter.discovering = false;
            }
            _scanTimeoutTimer.stop();
        }

        root._actionSeq++;
        root._activeSeq = root._actionSeq;
        root._activeKind = kind;
        root._activeAddr = addr;
        root._activeSilent = Boolean(silent);
        root._actionExited = false;
        root._actionStdoutDone = false;
        root._actionExitCode = 0;
        root._actionStdoutText = "";

        if (!silent) {
            root.actionErrorAddress = "";
            root.actionErrorMessage = "";
            if (kind === "pair") {
                root.pairingAddress = addr;
                root.connectingAddress = "";
            } else if (kind === "connect") {
                root.connectingAddress = addr;
                root.pairingAddress = "";
            }
        }

        _actionTimeoutTimer.restart();
        actionProc.command = ["mirai-bluetooth", kind, addr];
        actionProc.running = true;
        return true;
    }

    function connectDevice(dev) {
        var addr = _resolveAddress(dev);
        if (!addr) return false;
        root._userDisconnectedAddr = "";
        root._autoConnectDoneForCycle = true;
        var d = findDevice(addr);
        if (d && !d.trusted) {
            d.trusted = true;
        }
        return _startAction("connect", addr, false);
    }

    function pairDevice(dev) {
        var addr = _resolveAddress(dev);
        if (!addr) return false;
        root._userDisconnectedAddr = "";
        root._autoConnectDoneForCycle = true;
        var d = findDevice(addr);
        if (d && !d.trusted) {
            d.trusted = true;
        }
        return _startAction("pair", addr, false);
    }

    function disconnectDevice(dev) {
        var addr = _resolveAddress(dev);
        if (!addr) return false;
        root._userDisconnectedAddr = addr;
        _autoConnectTimer.stop();
        return _startAction("disconnect", addr, false);
    }

    function forgetDevice(dev) {
        var addr = _resolveAddress(dev);
        if (!addr) return false;
        if (addr === root.lastDeviceAddress) {
            ConfigService.clearLastBluetoothDevice();
        }
        if (root._userDisconnectedAddr === addr) {
            root._userDisconnectedAddr = "";
        }
        return _startAction("forget", addr, false);
    }

    function trustDevice(dev, trusted) {
        var addr = _resolveAddress(dev);
        if (!addr) return false;
        var val = (trusted === undefined) ? true : Boolean(trusted);
        var d = findDevice(addr);
        if (d) {
            d.trusted = val;
        }
        Quickshell.execDetached(["mirai-bluetooth", "trust", addr, val ? "on" : "off"]);
        return true;
    }

    function setAutoConnect(enabled) {
        ConfigService.setBluetoothAutoConnect(Boolean(enabled));
    }

    function triggerAutoConnect() {
        root._autoConnectDoneForCycle = false;
        root._autoConnectRetries = 0;
        root._userDisconnectedAddr = "";
        root._attemptAutoConnect();
    }

    // =========================================================================
    // IPC Target
    // =========================================================================
    IpcHandler {
        target: "bluetooth"

        function togglePower(): bool {
            return root.togglePower();
        }

        function startScan(): string {
            root.startScan();
            return "ok";
        }

        function stopScan(): string {
            root.stopScan();
            return "ok";
        }

        function connect(target: string): string {
            return root.connectDevice(target) ? "ok" : "error";
        }

        function disconnect(target: string): string {
            return root.disconnectDevice(target) ? "ok" : "error";
        }

        function pair(target: string): string {
            return root.pairDevice(target) ? "ok" : "error";
        }

        function forget(target: string): string {
            return root.forgetDevice(target) ? "ok" : "error";
        }

        function trust(target: string): string {
            return root.trustDevice(target, true) ? "ok" : "error";
        }

        function autoConnect(): string {
            root.triggerAutoConnect();
            return "ok";
        }

        function status(): string {
            var conn = [];
            for (var i = 0; i < root.connectedDevices.length; i++) {
                var d = root.connectedDevices[i];
                conn.push({
                    address: d.address,
                    name: root.deviceDisplayName(d),
                    trusted: d.trusted,
                    battery: root.batteryPercent(d)
                });
            }
            return JSON.stringify({
                available: root.available,
                enabled: root.enabled,
                blocked: root.blocked,
                discovering: root.discovering,
                agentReady: root.agentReady,
                autoConnect: root.autoConnect,
                lastDeviceAddress: root.lastDeviceAddress,
                lastDeviceName: root.lastDeviceName,
                connected: conn
            }, null, 2);
        }

        function ping(): string {
            return "pong";
        }
    }

    Component.onCompleted: {
        agentProc.running = true;
        if (root.defaultAdapter) {
            root._syncConnectedSnapshot(false);
        }
        _startupTimer.restart();
    }
}
