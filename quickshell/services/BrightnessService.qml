pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root

    // =========================================================================
    // Strictly Backlight State & Properties
    // =========================================================================
    property bool available: false
    property real brightness: 0.8
    property int maxBrightness: 100
    property string deviceName: ""

    readonly property string brightnessLabel: Math.round(brightness * 100) + "%"

    readonly property string iconKey: {
        var pct = brightness * 100;
        if (pct < 33) return "brightnessLow";
        if (pct < 66) return "brightnessMedium";
        return "brightnessHigh";
    }

    // =========================================================================
    // Initial Device Discovery & sysfs Read
    // =========================================================================
    property Process _discoverProc: Process {
        id: discProc
        command: [
            "sh", "-c",
            "for dev in /sys/class/backlight/*; do\n" +
            "  if [ -d \"$dev\" ]; then\n" +
            "    name=$(basename \"$dev\")\n" +
            "    cur=$(cat \"$dev/brightness\" 2>/dev/null || echo 0)\n" +
            "    max=$(cat \"$dev/max_brightness\" 2>/dev/null || echo 100)\n" +
            "    echo \"$name\t$cur\t$max\"\n" +
            "    exit 0\n" +
            "  fi\n" +
            "done\n"
        ]
        stdout: SplitParser {
            onRead: line => {
                var parts = line.trim().split("\t");
                if (parts.length >= 3) {
                    root.deviceName = parts[0];
                    var cur = parseFloat(parts[1]) || 0;
                    var max = parseFloat(parts[2]) || 1;
                    root.maxBrightness = max;
                    if (!root.writer.running && !root.pending)
                        root.brightness = Math.max(0.0, Math.min(1.0, cur / max));
                    root.available = true;
                }
            }
        }
    }

    function refreshBrightness() {
        if (!discProc.running) {
            discProc.running = true;
        }
    }

    // =========================================================================
    // Live Kernel udev Backlight Event Stream
    // =========================================================================
    property Process _udevMonitor: Process {
        id: udevProc
        command: ["stdbuf", "-oL", "udevadm", "monitor", "--udev", "--subsystem-match=backlight"]
        stdout: SplitParser {
            onRead: line => {
                root.refreshBrightness();
            }
        }
    }

    // =========================================================================
    // Mutations via brightnessctl
    // =========================================================================
    property int pending: 0
    property bool restored: false
    property Timer startup: Timer {
        running: ConfigService.ready && root.available && !root.restored
        interval: 550
        onTriggered: {
            root.restored = true;
            const saved = ConfigService.session;
            if (saved.backlight === root.deviceName && saved.brightness >= 1 && saved.brightness <= 100
                    && Math.round(root.brightness * 100) !== saved.brightness)
                root.setBrightness(saved.brightness / 100);
        }
    }

    property Process writer: Process {
        property int requested
        property string device
        onExited: (code, status) => {
            if (code === 0 && status === 0 && ConfigService.ready) {
                ConfigService.session.backlight = device;
                ConfigService.session.brightness = requested;
                ConfigService.save();
            } else {
                console.warn("Could not save brightness for", device);
            }
            Qt.callLater(root.flushBrightness);
        }
    }

    function flushBrightness() {
        if (root.writer.running) return;
        if (!root.pending) {
            root.refreshBrightness();
            return;
        }
        root.writer.requested = root.pending;
        root.writer.device = root.deviceName;
        root.pending = 0;
        root.writer.command = ["brightnessctl", "-d", root.writer.device, "set", root.writer.requested + "%"];
        root.writer.running = true;
    }

    function setBrightness(pct) {
        let v = Number(pct);
        if (!isFinite(v) || !root.available) return false;
        if (v > 1.0) v /= 100.0;
        root.restored = true;
        root.brightness = Math.max(0.01, Math.min(1.0, v));
        root.pending = Math.round(root.brightness * 100);
        root.flushBrightness();
        return true;
    }

    function stepBrightness(delta) {
        var cur = root.brightness;
        var next = Math.max(0.01, Math.min(1.0, cur + delta));
        return setBrightness(next);
    }

    // =========================================================================
    // IPC Target
    // =========================================================================
    IpcHandler {
        target: "brightness"

        function get(): string {
            return root.brightnessLabel;
        }

        function set(pct: real): string {
            root.setBrightness(pct);
            return root.brightnessLabel;
        }

        function step(delta: real): string {
            root.stepBrightness(delta);
            return root.brightnessLabel;
        }

        function ping(): string {
            return "pong";
        }
    }

    Component.onCompleted: {
        discProc.running = true;
        udevProc.running = true;
    }
}
