pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root

    // =========================================================================
    // Ref-Counted Subscription Engine
    // =========================================================================
    property int subscriberCount: 0
    readonly property bool active: subscriberCount > 0

    function retain() {
        root.subscriberCount++;
        if (root.subscriberCount === 1) {
            refresh();
            pollTimer.restart();
        }
    }

    function release() {
        if (root.subscriberCount > 0) {
            root.subscriberCount--;
            if (root.subscriberCount === 0) {
                pollTimer.stop();
            }
        }
    }

    property Timer pollTimer: Timer {
        id: pollTimer
        interval: 1500
        repeat: true
        running: root.active
        onTriggered: root.refresh()
    }

    // =========================================================================
    // Monitored Telemetry Metrics
    // =========================================================================
    property real cpuPercent: 0.0
    readonly property real cpuUsage: cpuPercent
    property int cpuTemp: 0
    property int cpuCores: 1

    property real ramPercent: 0.0
    property real ramUsedGb: 0.0
    property real ramTotalGb: 0.0
    readonly property real ramAvailGb: Math.max(0, ramTotalGb - ramUsedGb)
    readonly property string ramAvailStr: ramAvailGb.toFixed(1) + " GB"
    readonly property string ramFormatted: ramUsedGb.toFixed(1) + " / " + ramTotalGb.toFixed(1) + " GB"

    property real diskPercent: 0.0
    property real diskUsedGb: 0.0
    property real diskTotalGb: 0.0
    readonly property real storagePercent: diskPercent
    readonly property real storageAvailGb: Math.max(0, diskTotalGb - diskUsedGb)
    readonly property string storageAvailStr: storageAvailGb.toFixed(0) + " GB"
    readonly property string diskFormatted: diskUsedGb.toFixed(0) + " / " + diskTotalGb.toFixed(0) + " GB"

    property string netRxRate: "0 B/s"
    property string netTxRate: "0 B/s"
    readonly property string netRxStr: netRxRate
    readonly property string netTxStr: netTxRate
    property real netRxRateRaw: 0.0
    property real netTxRateRaw: 0.0

    // Internal calculation registers
    property real _lastCpuIdle: 0.0
    property real _lastCpuTotal: 0.0
    property real _lastNetRx: 0.0
    property real _lastNetTx: 0.0

    // =========================================================================
    // Direct /proc & /sys Metric Collector Process
    // =========================================================================
    property Process _statsProc: Process {
        id: statsProc
        command: [
            "python3", "-c",
            "import os, glob, json\n" +
            "with open('/proc/stat') as f:\n" +
            "    fields = [float(x) for x in f.readline().split()[1:]]\n" +
            "idle = fields[3] + (fields[4] if len(fields) > 4 else 0)\n" +
            "total = sum(fields)\n" +
            "mem = {}\n" +
            "with open('/proc/meminfo') as f:\n" +
            "    for line in f:\n" +
            "        p = line.split(':')\n" +
            "        if len(p) == 2:\n" +
            "            mem[p[0].strip()] = float(p[1].split()[0])\n" +
            "total_kb = mem.get('MemTotal', 1)\n" +
            "avail_kb = mem.get('MemAvailable', 0)\n" +
            "used_kb = total_kb - avail_kb\n" +
            "ram_pct = round((used_kb / total_kb) * 100, 1)\n" +
            "st = os.statvfs(os.path.expanduser('~'))\n" +
            "d_total = st.f_blocks * st.f_frsize\n" +
            "d_avail = st.f_bavail * st.f_frsize\n" +
            "d_used = d_total - d_avail\n" +
            "disk_pct = round((d_used / d_total) * 100, 1) if d_total else 0\n" +
            "temp = 0\n" +
            "for p in glob.glob('/sys/class/hwmon/hwmon*/temp1_input'):\n" +
            "    try:\n" +
            "        with open(p) as f:\n" +
            "            t = int(f.read().strip()) // 1000\n" +
            "            if t > 0: temp = t; break\n" +
            "    except Exception: pass\n" +
            "rx = 0; tx = 0\n" +
            "try:\n" +
            "    with open('/proc/net/dev') as f:\n" +
            "        for line in f.readlines()[2:]:\n" +
            "            parts = line.split()\n" +
            "            if len(parts) >= 10:\n" +
            "                rx += float(parts[1])\n" +
            "                tx += float(parts[9])\n" +
            "except Exception: pass\n" +
            "print(json.dumps({\n" +
            "    'cpu': {'idle': idle, 'total': total, 'temp': temp, 'cores': os.cpu_count() or 1},\n" +
            "    'ram': {'percent': ram_pct, 'usedGb': round(used_kb / 1048576, 2), 'totalGb': round(total_kb / 1048576, 2)},\n" +
            "    'disk': {'percent': disk_pct, 'usedGb': round(d_used / (1024**3), 1), 'totalGb': round(d_total / (1024**3), 1)},\n" +
            "    'net': {'rx': rx, 'tx': tx}\n" +
            "}))\n"
        ]
        stdout: SplitParser {
            onRead: line => {
                try {
                    var data = JSON.parse(line.trim());
                    if (data) {
                        // CPU Calculation
                        if (data.cpu) {
                            if (root._lastCpuTotal > 0) {
                                var dIdle = data.cpu.idle - root._lastCpuIdle;
                                var dTot = data.cpu.total - root._lastCpuTotal;
                                if (dTot > 0) {
                                    root.cpuPercent = Math.max(0.0, Math.min(100.0, Math.round(((dTot - dIdle) / dTot) * 100)));
                                }
                            }
                            root._lastCpuIdle = data.cpu.idle;
                            root._lastCpuTotal = data.cpu.total;
                            root.cpuTemp = data.cpu.temp || 0;
                            root.cpuCores = data.cpu.cores || 1;
                        }

                        // RAM
                        if (data.ram) {
                            root.ramPercent = data.ram.percent;
                            root.ramUsedGb = data.ram.usedGb;
                            root.ramTotalGb = data.ram.totalGb;
                        }

                        // Disk
                        if (data.disk) {
                            root.diskPercent = data.disk.percent;
                            root.diskUsedGb = data.disk.usedGb;
                            root.diskTotalGb = data.disk.totalGb;
                        }

                        // Net
                        if (data.net) {
                            if (root._lastNetRx > 0) {
                                var rxDiff = Math.max(0, (data.net.rx - root._lastNetRx) / 1.5);
                                var txDiff = Math.max(0, (data.net.tx - root._lastNetTx) / 1.5);
                                root.netRxRateRaw = rxDiff;
                                root.netTxRateRaw = txDiff;
                                root.netRxRate = root._formatRate(rxDiff);
                                root.netTxRate = root._formatRate(txDiff);
                            }
                            root._lastNetRx = data.net.rx;
                            root._lastNetTx = data.net.tx;
                        }
                    }
                } catch (e) { }
            }
        }
    }

    function _formatRate(bytes) {
        if (bytes < 1024) return Math.round(bytes) + " B/s";
        if (bytes < 1024 * 1024) return (bytes / 1024).toFixed(1) + " KB/s";
        return (bytes / (1024 * 1024)).toFixed(1) + " MB/s";
    }

    function refresh() {
        if (!statsProc.running) {
            statsProc.running = true;
        }
    }

    // =========================================================================
    // IPC Target
    // =========================================================================
    IpcHandler {
        target: "sysmon"

        function retain(): int {
            root.retain();
            return root.subscriberCount;
        }

        function release(): int {
            root.release();
            return root.subscriberCount;
        }

        function stats(): string {
            return JSON.stringify({
                cpu: { usage: root.cpuPercent, temp: root.cpuTemp, cores: root.cpuCores },
                ram: { percent: root.ramPercent, usedGb: root.ramUsedGb, totalGb: root.ramTotalGb },
                disk: { percent: root.diskPercent, usedGb: root.diskUsedGb, totalGb: root.diskTotalGb },
                network: { rx: root.netRxRate, tx: root.netTxRate },
                subscribers: root.subscriberCount
            }, null, 2);
        }

        function ping(): string {
            return "pong";
        }
    }
}
