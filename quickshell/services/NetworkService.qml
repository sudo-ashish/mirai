pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking

Scope {
    id: root

    // =========================================================================
    // Native Quickshell.Networking State
    // =========================================================================
    readonly property bool wifiEnabled: Networking.wifiEnabled

    // Find primary Wi-Fi and Wired devices
    function primaryDevice(type) {
        const devices = Networking.devices ? Networking.devices.values : [];
        let fallback = null;
        for (const device of devices) {
            if (!device || device.type !== type) continue;
            if (device.connected) return device;
            if (!fallback) fallback = device;
        }
        return fallback;
    }
    readonly property WifiDevice wifiDevice: primaryDevice(DeviceType.Wifi)
    readonly property WiredDevice wiredDevice: primaryDevice(DeviceType.Wired)

    readonly property bool isWiredConnected: wiredDevice ? wiredDevice.connected : false

    // Active Wi-Fi Network
    readonly property WifiNetwork activeWifiNetwork: {
        if (!wifiDevice || !wifiDevice.networks || !wifiDevice.networks.values) return null;
        var nets = wifiDevice.networks.values;
        for (var i = 0; i < nets.length; i++) {
            var n = nets[i];
            if (n && n.connected) return n;
        }
        return null;
    }

    readonly property bool isWifiConnected: activeWifiNetwork !== null
    readonly property string currentSsid: activeWifiNetwork ? activeWifiNetwork.name : ""
    readonly property int wifiSignalStrength: activeWifiNetwork ? Math.round(activeWifiNetwork.signalStrength * 100) : 0

    // Categorized Networks
    readonly property var knownNetworks: {
        var list = [];
        if (!wifiDevice || !wifiDevice.networks || !wifiDevice.networks.values) return list;
        var nets = wifiDevice.networks.values;
        for (var i = 0; i < nets.length; i++) {
            var n = nets[i];
            if (n && n.known && !n.connected) {
                list.push(n);
            }
        }
        return list;
    }

    readonly property var otherNetworks: {
        var list = [];
        if (!wifiDevice || !wifiDevice.networks || !wifiDevice.networks.values) return list;
        var nets = wifiDevice.networks.values;
        for (var i = 0; i < nets.length; i++) {
            var n = nets[i];
            if (n && !n.known && !n.connected && n.name) {
                list.push(n);
            }
        }
        return list;
    }

    // Dynamic Semantic Icon Key
    readonly property string iconKey: {
        if (isWiredConnected) return "ethernet";
        if (!wifiEnabled) return "wifiOff";
        if (!isWifiConnected) return "wifiOff";
        if (wifiSignalStrength >= 66) return "wifi";
        if (wifiSignalStrength >= 33) return "wifi2";
        if (wifiSignalStrength > 0) return "wifi1";
        return "wifiOff";
    }

    // =========================================================================
    // Radio & Connection Actions
    // =========================================================================
    SessionPreference {
        id: wifiPreference
        key: "wifi"
        actual: root.wifiEnabled ? "on" : "off"
        available: Networking.wifiHardwareEnabled && root.wifiDevice !== null
        choices: ["on", "off"]
        onApply: value => Networking.wifiEnabled = value === "on"
    }

    function toggleWifi() {
        const next = (wifiPreference.pending || wifiPreference.actual) !== "on";
        return wifiPreference.request(next ? "on" : "off") ? next : root.wifiEnabled;
    }

    property int scanUsers: 0
    property Timer scanBurst: Timer {
        interval: 10000
        onTriggered: Qt.callLater(root.updateScanner)
    }

    function updateScanner() {
        if (root.wifiDevice)
            root.wifiDevice.scannerEnabled = root.wifiEnabled && (root.scanUsers > 0 || scanBurst.running);
    }

    onWifiDeviceChanged: Qt.callLater(root.updateScanner)
    onWifiEnabledChanged: Qt.callLater(root.updateScanner)

    function setScannerEnabled(en) {
        root.scanUsers = Math.max(0, root.scanUsers + (en ? 1 : -1));
        root.updateScanner();
    }

    function scanWifi() {
        scanBurst.restart();
        root.updateScanner();
    }

    function disconnectCurrent() {
        if (activeWifiNetwork) {
            disconnect(activeWifiNetwork);
        }
    }

    function needsPassword(net) {
        return !!net && [WifiSecurityType.WpaPsk, WifiSecurityType.Wpa2Psk,
            WifiSecurityType.Sae, WifiSecurityType.StaticWep].includes(net.security);
    }

    function securityLabel(net) {
        return net ? WifiSecurityType.toString(net.security) : "";
    }

    property var connectingNetwork: null
    property string connectionError: ""
    Connections {
        target: root.connectingNetwork
        function onConnectionFailed(reason) {
            root.connectionError = ConnectionFailReason.toString(reason);
            root.connectingNetwork = null;
        }
        function onConnectedChanged() {
            if (root.connectingNetwork && root.connectingNetwork.connected)
                root.connectingNetwork = null;
        }
    }

    function connect(net) {
        if (net && typeof net.connect === "function") {
            root.connectingNetwork = net;
            root.connectionError = "";
            net.connect();
        }
    }

    function connectWithPsk(net, psk) {
        if (net && typeof net.connectWithPsk === "function") {
            root.connectingNetwork = net;
            root.connectionError = "";
            net.connectWithPsk(psk);
        }
    }

    function disconnect(net) {
        if (net && typeof net.disconnect === "function") {
            net.disconnect();
        }
    }

    function forget(net) {
        if (net && typeof net.forget === "function") {
            net.forget();
        }
    }

    // =========================================================================
    // DNS Provider Switcher
    // =========================================================================
    readonly property string dnsProvider: ConfigService.network.dnsProvider || "DHCP"

    property string dnsError: ""
    property Process dnsProcess: Process {
        property string requested: ""
        onExited: (code, status) => {
            if (code === 0 && status === 0)
                ConfigService.setDnsProvider(requested);
            else
                root.dnsError = "DNS change failed. Check the connection and permissions.";
        }
    }

    function setDnsProvider(provider) {
        if (dnsProcess.running || !["Cloudflare", "Google", "DHCP"].includes(provider)) return false;
        root.dnsError = "";
        dnsProcess.requested = provider;
        dnsProcess.command = ["mirai-dns", provider];
        dnsProcess.running = true;
        return true;
    }

    // =========================================================================
    // Ref-Counted RX/TX Network Telemetry
    // =========================================================================
    property int _telemetrySubscribers: 0
    property string rxRateFormatted: "0 B/s"
    property string txRateFormatted: "0 B/s"
    property real _sampleTime: 0
    property real _lastRxBytes: 0
    property real _lastTxBytes: 0

    property Timer _telemetryTimer: Timer {
        interval: 1000
        repeat: true
        running: root._telemetrySubscribers > 0
        onTriggered: root._pollThroughput()
    }

    function retainTelemetry() {
        root._telemetrySubscribers++;
        if (root._telemetrySubscribers === 1) {
            root._sampleTime = 0;
            _pollThroughput();
        }
    }

    function releaseTelemetry() {
        if (root._telemetrySubscribers > 0) {
            root._telemetrySubscribers--;
        }
    }

    function _formatBytes(bytes) {
        if (bytes < 1024) return Math.round(bytes) + " B/s";
        if (bytes < 1024 * 1024) return (bytes / 1024).toFixed(1) + " KB/s";
        return (bytes / (1024 * 1024)).toFixed(1) + " MB/s";
    }

    readonly property string telemetryInterface: root.isWiredConnected ? root.wiredDevice.name
        : root.isWifiConnected && root.wifiDevice ? root.wifiDevice.name : ""
    onTelemetryInterfaceChanged: {
        root._sampleTime = 0;
        root.rxRateFormatted = "0 B/s";
        root.txRateFormatted = "0 B/s";
    }

    property Process _netDevProc: Process {
        id: netDevProc
        command: ["awk", "-v", "dev=" + root.telemetryInterface + ":",
            "$1 == dev {print $1, $2, $10}", "/proc/net/dev"]
        stdout: SplitParser {
            onRead: line => {
                var parts = line.trim().split(/\s+/);
                if (parts.length === 3 && parts[0] === root.telemetryInterface + ":") {
                    var rx = parseFloat(parts[1]) || 0;
                    var tx = parseFloat(parts[2]) || 0;
                    const now = Date.now();
                    const elapsed = (now - root._sampleTime) / 1000;
                    if (root._sampleTime > 0 && elapsed > 0) {
                        var rxDiff = Math.max(0, rx - root._lastRxBytes);
                        var txDiff = Math.max(0, tx - root._lastTxBytes);
                        root.rxRateFormatted = root._formatBytes(rxDiff / elapsed);
                        root.txRateFormatted = root._formatBytes(txDiff / elapsed);
                    }
                    root._sampleTime = now;
                    root._lastRxBytes = rx;
                    root._lastTxBytes = tx;
                }
            }
        }
    }

    function _pollThroughput() {
        if (root.telemetryInterface && !netDevProc.running) {
            netDevProc.running = true;
        }
    }

    // =========================================================================
    // Wi-Fi QR Code Generator (On-Demand)
    // =========================================================================
    property var qrMatrix: []
    property int qrSize: 0
    property bool qrLoading: false
    property string qrError: ""

    property string qrSsid: ""
    property Process _qrProc: Process {
        id: qrProc
        command: ["mirai-network-qr", "--meta"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                root.qrLoading = false;
                if (root.qrSsid !== root.currentSsid) return;
                var lines = String(text || "").trim().split("\n");
                if (lines.length > 1) {
                    var matrix = [];
                    for (var i = 1; i < lines.length; i++) {
                        var row = lines[i].trim();
                        if (row.length > 0) {
                            matrix.push(row);
                        }
                    }
                    root.qrMatrix = matrix;
                    root.qrSize = matrix.length;
                    root.qrError = "";
                } else {
                    root.qrError = "No active connection to share";
                }
            }
        }
        stderr: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                var err = String(text || "").trim();
                if (err && root.qrMatrix.length === 0) {
                    root.qrError = err;
                    root.qrLoading = false;
                }
            }
        }
    }

    onActiveWifiNetworkChanged: {
        root.qrMatrix = [];
        root.qrSize = 0;
        root.qrSsid = "";
        root.connectionError = "";
    }

    function generateWifiQr() {
        if (qrProc.running || !root.activeWifiNetwork || !root.wifiDevice) return;
        root.qrSsid = root.currentSsid;
        root.qrLoading = true;
        root.qrError = "";
        root.qrMatrix = [];
        root.qrSize = 0;
        qrProc.command = ["mirai-network-qr", "--meta", root.wifiDevice.name];
        qrProc.running = true;
    }

    // =========================================================================
    // IPC Target
    // =========================================================================
    IpcHandler {
        target: "network"

        function toggleWifi(): bool {
            return root.toggleWifi();
        }

        function setDns(provider: string): string {
            return root.setDnsProvider(provider) ? "ok" : "error";
        }

        function ping(): string {
            return "pong";
        }
    }
}
